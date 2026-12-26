import NibtreeKit
import NibtreeUI
import SwiftUI

/// The bar at the bottom of the window (`src/lib/views/StatusBar.svelte`): the repository on the screen with its state,
/// then what runs, the notifications and the project's links. What a click on the branch, sync, changes and conflicts
/// does comes with parts 38, 30, 37 and 39.
struct MainStatusBar: View {
    let store: WorkspaceStore
    let changes: ChangesStore
    let tabs: TabsStore
    let texts: FilesInEditor
    let settings: SettingsStore
    let notifications: NotificationStore
    let chrome: WindowChrome
    var look = NStatusBarLook.flat
    let pickRepository: @MainActor () -> Void
    let openLink: @MainActor (HelpLink) -> Void
    /// Where the bug button is in the window, for its menu.
    @State private var bugBox = CGRect.zero

    var body: some View {
        NStatusBar(
            look: look,
            start: {
                switch store.shownRepository(changes, shownTab: tabs.shown, isAuto: isAuto) {
                case .repository(let repository): state(of: repository)
                case .outside: outside
                case .nothing:
                    if let workspace = store.workspace {
                        NStatusItem(text: workspace.name, icon: .folder)
                    }
                }
            },
            end: {
                FileStatusItems(tabs: tabs, texts: texts)
                work
                bell
                NStatusItem(icon: .star, label: "Star on GitHub", action: { openLink(.star) })
                    .help("Star Nibtree on GitHub")
                NStatusItem(icon: .bug, label: "Report an issue", action: { openFeedbackMenu() })
                    .help("Report a bug or request a feature")
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .global)
                    } action: { box in
                        bugBox = box
                    }
            })
    }

    private var isAuto: Bool { settings.state.followsOpenTab }

    // MARK: The repository

    @ViewBuilder
    private func state(of repository: RepoInfo) -> some View {
        NStatusItem(text: repository.name, icon: .folderGit, action: { pickRepository() })
            .help("Repository \(repository.root)\(isAuto ? " (Auto)" : ""). Click to select a repository.")
        if let status = store.statuses[repository.root] {
            if let branch = ChangeWords.statusBranch(status.head) {
                NStatusItem(text: branch, icon: .branch, limit: .branch)
                    .help("Branch \(branch) of \(repository.name). Click to check out another branch.")
            }
            sync(RowSync(status.head), isOff: store.busy != nil || status.op.kind != .none)
            files(status.files, of: repository)
            if status.op.kind != .none {
                NStatusItem(text: status.op.description, limit: .operation)
            }
        }
    }

    /// Dimmed while git works or a merge or rebase is stopped. Only a button can be off, so it is one then.
    @ViewBuilder
    private func sync(_ sync: RowSync, isOff: Bool) -> some View {
        let action: (() -> Void)? = isOff ? {} : nil
        switch sync {
        case .hidden:
            EmptyView()
        case .publish:
            NStatusItem(icon: .cloudUpload, label: "Publish Branch", disabled: isOff, action: action)
                .help(sync.tooltip)
        case .sync:
            NStatusItem(
                text: sync.badge, icon: .sync, label: "Synchronize Changes", disabled: isOff, action: action
            )
            .help(sync.tooltip)
        }
    }

    @ViewBuilder
    private func files(_ files: [FileStatus], of repository: RepoInfo) -> some View {
        let conflicts = files.filter(\.conflicted).count
        if !files.isEmpty {
            NStatusItem(text: ChangeWords.count(files.count, "change", "changes"), icon: .gitCompare)
                .help("Changed files in \(repository.name). Click to see them in a tab.")
        }
        if conflicts > 0 {
            NStatusItem(text: ChangeWords.count(conflicts, "conflict", "conflicts"), icon: .alert, tone: .danger)
                .help("Resolve conflicts in \(repository.name)")
        }
    }

    /// A file that is in no repository.
    @ViewBuilder
    private var outside: some View {
        if store.repositories.isEmpty {
            NStatusItem(text: "No repository", icon: .folder)
                .help("This file is not inside a git repository")
        } else {
            NStatusItem(text: "No repository", icon: .folder, action: { pickRepository() })
                .help("This file is not inside a git repository. Click to select a repository.")
        }
    }

    // MARK: The window

    @ViewBuilder
    private var work: some View {
        if let busy = store.busy {
            NStatusItem(
                text: "\(busy)...", leading: { NSpinner(label: busy, size: .small) }, trailing: { EmptyView() })
        } else if let loading = store.loadingChanges {
            NStatusItem(
                text: OpeningProgress.loadingChanges(done: loading.done, total: loading.total),
                leading: { NSpinner(label: "Reading changes", size: .small) }, trailing: { EmptyView() }
            )
            .help("Reading the changes of each repository; you can already work")
        }
    }

    private var bell: some View {
        let unread = notifications.list.unreadAlerts
        let isQuiet = settings.preferences[Preferences.notificationsDoNotDisturb]
        return NStatusItem(
            icon: isQuiet ? .bellOff : .bell, label: "Notifications",
            open: settings.state.panels.shown.contains(.notifications),
            action: { settings.update { $0.togglePanel(.notifications) } },
            leading: { EmptyView() },
            trailing: {
                if unread > 0 {
                    NBadge(
                        count: unread, tone: notifications.list.hasUnreadError ? .danger : .warning, size: .small)
                }
            }
        )
        .help(
            NotificationList.bellTitle(
                unread: unread, total: notifications.list.entries.count, doNotDisturb: isQuiet))
    }

    /// Bug report or feature request, above the button, where the current app has it.
    private func openFeedbackMenu() {
        chrome.openContextMenu(
            Self.feedbackItems(openLink), at: CGPoint(x: bugBox.maxX - 200, y: bugBox.minY - 76))
    }

    static func feedbackItems(_ openLink: @escaping @MainActor (HelpLink) -> Void) -> [NMenuItem] {
        [
            .command(NMenuCommand(label: "Report a Bug", hint: "GitHub issue") { openLink(.reportBug) }),
            .command(NMenuCommand(label: "Request a Feature", hint: "GitHub issue") { openLink(.requestFeature) }),
        ]
    }
}

/// What the status bar says of the text that shows. Apart from the bar, so that a caret that moves draws only this.
private struct FileStatusItems: View {
    let tabs: TabsStore
    let texts: FilesInEditor

    var body: some View {
        if let shown = tabs.shown, let editor = texts.editor(of: shown), editor.text != nil {
            NStatusItem(text: editor.place.text).help("Cursor position")
            // The click opens Settings > Editor with part 52.
            NStatusItem(text: editor.indent.text).help(editor.indent.tooltip)
            NStatusItem(text: texts.file(at: shown)?.details?.eol == .crlf ? "CRLF" : "LF").help("Line endings")
            NStatusItem(text: FileLanguage.name(of: shown)).help("Language")
        }
    }
}
