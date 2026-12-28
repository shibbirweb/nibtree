import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The room of the editors: its groups, each with its place in the split tree and a line to drag between two of them
/// (`src/lib/views/Workspace.svelte`). Only it looks at the tabs, so opening and closing one draws no panel again.
struct EditorArea: View {
    let store: WorkspaceStore
    let tabs: TabsStore
    let files: FilesInEditor
    let settings: SettingsStore
    let bar: NavigationBar
    let chrome: WindowChrome
    let commands: @MainActor () -> CommandRunner?
    @State private var size = CGSize.zero

    /// A group in the grid.
    private struct Cell: NGridGroup {
        let group: EditorGroup
        let rect: NGridRect

        var id: String { String(group.id) }
    }

    var body: some View {
        let groups = tabs.groups
        let rects = groups.layout.rects()
        let lines = groups.layout.splitters()
        NSplitGrid(
            groups: groups.groups.map { Cell(group: $0, rect: NGridRect(rects[$0.id] ?? GroupRect())) },
            splitters: lines.map { NGridSplitter($0) },
            look: settings.preferences[Preferences.roundedPanels] ? .rounded : .flat,
            focused: String(groups.focused.id), onFocus: { focus($0) }
        ) { cell, _ in
            EditorGroupContent(
                group: cell.group, isFocused: groups.groups.count == 1 || cell.group.id == groups.focused.id,
                store: store, tabs: tabs, files: files, settings: settings, bar: bar, chrome: chrome,
                commands: commands)
        } splitter: { place in
            if let line = lines.first(where: { $0.path == place.id }) {
                handle(line)
            }
        }
        .nibtreeMeasured { size = $0 }
    }

    private func focus(_ cellId: String) {
        if let groupId = Int(cellId) {
            tabs.focus(groupId)
        }
    }

    /// Of a split side by side it moves the left side's width, of the other the lower side's height.
    private func handle(_ line: GroupSplitter) -> some View {
        let length = line.length(width: size.width, height: size.height)
        let isAcross = line.direction == .right
        let least = GroupSplitter.least(of: length)
        let resize = { (points: Double, isDone: Bool) in
            if length > 0 {
                let share = points / length
                tabs.setRatio(isAcross ? share : 1 - share, at: line.path, isDone: isDone)
            }
        }
        return NResizeHandle(
            size: (length * (isAcross ? line.ratio : 1 - line.ratio)).rounded(), side: isAcross ? .left : .bottom,
            preset: .pane, max: max(least, length.rounded() - least), min: least,
            defaultSize: (length / 2).rounded(), label: "Resize editor groups", inPanel: true,
            onresize: { resize($0, false) }, oncommit: { resize($0, true) })
    }
}

extension NGridRect {
    init(_ rect: GroupRect) {
        self.init(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
    }
}

extension NGridSplitter {
    init(_ line: GroupSplitter) {
        self.init(
            id: line.path, direction: line.direction == .right ? .right : .down, rect: NGridRect(line.rect),
            ratio: line.ratio)
    }
}

/// A group (`src/lib/views/EditorGroupContent.svelte`): its tabs over what the one in front shows, or ways to start
/// while nothing is open.
private struct EditorGroupContent: View {
    let group: EditorGroup
    /// The strips of the others are dimmed.
    let isFocused: Bool
    let store: WorkspaceStore
    let tabs: TabsStore
    let files: FilesInEditor
    let settings: SettingsStore
    let bar: NavigationBar
    let chrome: WindowChrome
    let commands: @MainActor () -> CommandRunner?

    var body: some View {
        NStack(gap: .none, grow: true, surface: .editor) {
            if group.tabs.isEmpty {
                StartScreen(
                    group: group, store: store, settings: settings, bar: bar, chrome: chrome, commands: commands)
            } else {
                EditorTabs(
                    tabs: tabs, group: group, isFocused: isFocused, titles: files.unsaved.titles, settings: settings,
                    chrome: chrome)
                if let shown = group.active {
                    TabContent(
                        tabPath: shown, group: group, store: store, tabs: tabs, files: files, settings: settings,
                        bar: bar, chrome: chrome
                    )
                    .id(PathKey(shown))
                }
            }
        }
        .overlay(alignment: .topLeading) {
            let place = NavigationBar.Place.floating(group.id)
            if bar.place == place {
                NStack(direction: .row, paddingX: .md, paddingY: .sm) {
                    NavigationCrumbs(
                        bar: bar, place: place, target: bar.target(of: group), earlyKeys: chrome.earlyKeys)
                }
            }
        }
    }
}

/// What a tab shows. A part of the plan that brings a kind of tab gives it a view here.
private struct TabContent: View {
    let tabPath: String
    let group: EditorGroup
    let store: WorkspaceStore
    let tabs: TabsStore
    let files: FilesInEditor
    let settings: SettingsStore
    let bar: NavigationBar
    let chrome: WindowChrome

    var body: some View {
        if let file = files.file(at: tabPath) {
            FileView(
                file: file, group: group, files: files, store: store, settings: settings, bar: bar,
                earlyKeys: chrome.earlyKeys, close: { close() })
        } else if let text = files.untitled(at: tabPath) {
            UntitledView(text: text, groupId: group.id, settings: settings)
        } else if FileLanguage.isMedia(tabPath), TabKind.isFile(tabPath) {
            MediaPlaceholder(path: tabPath)
        } else {
            NSpacer()
        }
    }

    private func close() {
        Task {
            await tabs.close([tabPath], in: group.id)
        }
    }
}

/// The editor area without a tab (`src/lib/views/EmptyMain.svelte`): what a person may want to do first.
private struct StartScreen: View {
    let group: EditorGroup
    let store: WorkspaceStore
    let settings: SettingsStore
    let bar: NavigationBar
    let chrome: WindowChrome
    let commands: @MainActor () -> CommandRunner?

    var body: some View {
        let placement = settings.preferences[Preferences.fileToolbarBreadcrumbs]
            ? settings.preferences[Preferences.fileToolbar] : .none
        NStack(gap: .none, grow: true) {
            if placement == .top {
                navigation(.top)
            }
            ways
            if placement == .bottom {
                navigation(.bottom)
            }
        }
    }

    private func navigation(_ placement: NToolbarPlacement) -> some View {
        NToolbar(variant: .file, label: "Navigation Bar", placement: placement) {
            NavigationCrumbs(
                bar: bar, place: .group(group.id), target: bar.target(of: group), earlyKeys: chrome.earlyKeys)
        }
    }

    private var ways: some View {
        NStack(gap: .mdPlus, padding: .xl, align: .center, justify: .center, grow: true) {
            NLogo(size: .soft)
            NText(store.workspace?.name ?? AppInfo.name, variant: .title)
            NStack(gap: .xs) {
                ForEach(StartAction.all(settings.customKeys), id: \.label) { action in
                    row(action)
                }
            }
        }
    }

    private func row(_ action: StartAction) -> some View {
        let isDisabled = action.command.map { !(commands()?.has($0) ?? false) } ?? false
        return NRow(size: .entry, disabled: isDisabled, action: { run(action) }) {
            NIcon(Self.icon(action.icon), size: .regular, tone: .dim)
            NStack(grow: true) {
                NText(action.label, tone: .dim)
            }
            if let keys = action.keys {
                NText(keys, tone: .faint, size: .small)
            }
        }
    }

    private func run(_ action: StartAction) {
        if let command = action.command {
            commands()?.run(command)
        } else {
            settings.update { $0.showPanel(.files) }
        }
    }

    private static func icon(_ icon: StartAction.Icon) -> GMIconName {
        switch icon {
        case .changes: .gitCompare
        case .log: .history
        case .files: .listTree
        case .file: .file
        case .search: .search
        case .navigation: .chevronsRight
        }
    }
}
