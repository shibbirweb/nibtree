import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI

/// Welcome > Projects: the recent projects as one searchable list, or a greeting before there are any
/// (`src/lib/views/welcome/WelcomeProjects.svelte`). Clone comes with part 44: until then a click does nothing.
struct WelcomeProjects: View {
    let settings: SettingsStore
    let chrome: WindowChrome
    let messages: WindowMessages
    let isCovered: Bool
    let perform: @MainActor (HeaderMenuItem.Action) -> Void
    @State private var rows = NStackControl()

    var body: some View {
        let isUnreadable = settings.loadErrors[.state] != nil
        if !settings.state.hasRecent, !isUnreadable {
            greeting
        } else {
            NStack(gap: .lg, paddingX: .xxl, paddingY: .xxl, grow: true) {
                toolbar
                if isUnreadable {
                    NNotice(
                        "Recent projects could not be loaded because state.json could not be read.", tone: .warning
                    ) {
                        // It opens the settings, which come with part 52.
                        NLink("Open Settings") {}
                    }
                }
                list
            }
        }
    }

    /// The projects that match the search, and which of them is picked.
    private var found: (shown: [RecentEntry], picked: Int) {
        let shown = WelcomeList.filterEntries(
            RecentEntry.all(settings.state, besides: nil), by: chrome.welcome.query)
        return (shown, min(chrome.welcome.selected, max(0, shown.count - 1)))
    }

    // MARK: Before anything was opened

    private var greeting: some View {
        NStack(gap: .lg, padding: .xxxl, align: .center, justify: .center, grow: true) {
            NLogo(size: .large)
            NText("Welcome to Nibtree", variant: .display)
            NStack(gap: .xxs, align: .center) {
                NText("Open a folder with one repository, many repositories, or none yet.", tone: .dim)
                NText("Or clone one from a server.", tone: .dim)
            }
            NStack(direction: .row, gap: .xxxl, paddingY: .xl) {
                NTile(icon: .folder, label: "Open") { perform(.openFolder) }
                NTile(icon: .cloudDownload, label: "Clone Repository") {}
                NTile(icon: .folderGit, label: "Open Workspace") { perform(.openWorkspaceFile) }
            }
        }
    }

    // MARK: The search and the buttons

    private var toolbar: some View {
        NStack(direction: .row, gap: .mdPlus, align: .center) {
            NStack(grow: true) {
                NSearchField(
                    value: query, placeholder: "Search projects", label: "Search projects",
                    // No caret in a picture.
                    autofocus: !chrome.isStill, size: .large, width: .fill
                )
                .onKey { press($0) }
            }
            NButton("Open") { perform(.openFolder) }
                .help("Open Folder...")
            NButton("Clone") {}
                .help("Clone Repository...")
            NIconButton(icon: .more, label: "More actions", iconSize: .regular, size: .large) {
                chrome.openContextMenuAtPointer(Self.moreItems(perform))
            }
        }
    }

    private var query: Binding<String> {
        Binding { [chrome] in
            chrome.welcome.query
        } set: { [chrome] text in
            chrome.welcome.search(text)
        }
    }

    static func moreItems(_ perform: @escaping @MainActor (HeaderMenuItem.Action) -> Void) -> [NMenuItem] {
        [
            .command(NMenuCommand(label: "Open Workspace from File...") { perform(.openWorkspaceFile) }),
            .command(NMenuCommand(label: "Open Folder in New Window...") { perform(.openFolderInNewWindow) }),
        ]
    }

    /// The search field keeps the keyboard: the arrows pick a project, Return opens it, Delete forgets it.
    private func press(_ key: NFieldKey) -> Bool {
        // As they are now: a second key may come before the list is drawn again.
        let (shown, picked) = found
        let effect = WelcomeList.effect(
            of: Self.key(key.name), command: key.command, control: key.control, at: picked, of: shown.count,
            query: chrome.welcome.query)
        switch effect {
        case nil:
            return false
        case .pick(let index):
            chrome.welcome.selected = index
            rows.reveal(Self.rowId(index))
        case .open(let inNewWindow):
            open(shown[picked], inNewWindow: inNewWindow)
        case .remove:
            settings.update { $0.forgetRecent(shown[picked].content) }
        }
        return true
    }

    private static func key(_ name: NFieldKey.Name) -> WelcomeKey {
        switch name {
        case .up: .up
        case .down: .down
        case .home: .home
        case .end: .end
        case .enter: .enter
        case .backspace: .backspace
        case .delete: .delete
        }
    }

    // MARK: The list

    private static func rowId(_ index: Int) -> String { "welcome-project-\(index)" }

    private var list: some View {
        let (shown, picked) = found
        return NStack(gap: .none, grow: true, scroll: .y) {
            // By place, as a row under the pointer stays lit when another project takes its place.
            ForEach(Array(shown.enumerated()), id: \.offset) { index, entry in
                row(entry, at: index, isPicked: index == picked)
                    .id(Self.rowId(index))
            }
            if shown.isEmpty, !chrome.welcome.query.isEmpty {
                NStack(paddingX: .lg, paddingY: .xl) {
                    NText(WelcomeList.nothingMatches(chrome.welcome.query), tone: .dim)
                }
            }
        }
        .control(rows)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recent projects")
    }

    private func row(_ entry: RecentEntry, at index: Int, isPicked: Bool) -> some View {
        NRow(
            size: .large, selected: isPicked, actionsShown: isPicked ? .always : .hover,
            action: { open(entry, inNewWindow: NSEvent.modifierFlags.contains(.command)) },
            content: {
                NAvatar(
                    text: WelcomeList.projectInitials(entry.label), shape: .tile,
                    color: NAvatar.Color(rawValue: ProjectColor.of(entry.id).rawValue) ?? .blue)
                NStack(gap: .xxs, grow: true) {
                    NText(entry.label, weight: .semibold, truncate: true)
                    NText(WelcomeList.entrySubtitle(entry), tone: .dim, size: .small, truncate: true)
                }
            },
            actions: { menuButton(of: entry) }
        )
        .hearsPointer(
            onPoint: {
                if !isCovered, chrome.contextMenu == nil, chrome.welcome.selected != index {
                    chrome.welcome.selected = index
                }
            },
            onContextMenu: { spot in
                if !isCovered {
                    chrome.openContextMenu(items(of: entry), at: spot)
                }
            }
        )
        .help("Cmd+click to open in a new window")
    }

    private func menuButton(of entry: RecentEntry) -> some View {
        NIconButton(
            icon: .more, label: "Actions for \(entry.label)", iconSize: .large, size: .large, title: "Project actions"
        ) {
            chrome.openContextMenuAtPointer(items(of: entry))
        }
    }

    private func open(_ entry: RecentEntry, inNewWindow: Bool) {
        perform(inNewWindow ? .openRecentInNewWindow(entry.content) : .openRecent(entry.content))
    }

    private func items(of entry: RecentEntry) -> [NMenuItem] {
        Self.items(of: entry, settings: settings, messages: messages, perform: perform)
    }

    static func items(
        of entry: RecentEntry, settings: SettingsStore, messages: WindowMessages,
        perform: @escaping @MainActor (HeaderMenuItem.Action) -> Void
    ) -> [NMenuItem] {
        let paths = WelcomeList.entryPaths(entry)
        var items: [NMenuItem] = [
            .command(NMenuCommand(label: "Open") { perform(.openRecent(entry.content)) }),
            .command(
                NMenuCommand(label: "Open in New Window") { perform(.openRecentInNewWindow(entry.content)) }),
            .separator,
        ]
        if paths.count == 1 {
            items.append(
                .command(
                    NMenuCommand(label: "Reveal in Finder") {
                        if !SystemActions.reveal(paths[0]) {
                            messages.show(.error, "Could not show it")
                        }
                    }))
        }
        items += [
            .command(
                NMenuCommand(label: paths.count == 1 ? "Copy Path" : "Copy Paths") {
                    if SystemActions.copy(paths.joined(separator: "\n")) {
                        messages.show(.success, "Path copied")
                    } else {
                        messages.show(.error, "Could not copy the path")
                    }
                }),
            .separator,
            .command(
                NMenuCommand(label: "Remove from Recent Projects") {
                    settings.update { $0.forgetRecent(entry.content) }
                }),
        ]
        return items
    }
}
