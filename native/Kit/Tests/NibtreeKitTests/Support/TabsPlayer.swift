import Foundation

@testable import NibtreeKit

/// The tabs of a window on a core that the test plays, with a disk of a few files.
@MainActor
struct TabsPlayer {
    let player: StorePlayer
    let settings: SettingsStore
    let tabs: TabsStore
    let dialogs = WindowDialogs()

    /// "/w" with a.ts to f.ts, and "/v" with v.ts.
    init(_ folders: [String] = ["/w"], saveDelay: Duration = .milliseconds(20)) async throws {
        player = try StorePlayer(holds: false)
        player.folders = ["/w": [Samples.repo("/w")], "/v": [Samples.repo("/v")]]
        player.entries = [
            "/w": Samples.entries("a.ts", "b.ts", "c.ts", "d.ts", "e.ts", "f.ts"), "/v": Samples.entries("v.ts"),
        ]
        settings = SettingsStore(client: player.store.client)
        tabs = TabsStore(workspace: player.store, settings: settings, saveDelay: saveDelay)
        tabs.dialogs = dialogs
        if !folders.isEmpty {
            await open(folders)
        }
    }

    func open(_ folders: [String]) async {
        await player.store.open(folderPaths: folders)
        _ = await eventually { !tabs.isRestoring }
    }

    func stop() {
        player.stop()
    }

    /// Opens files of "/w" in tabs that stay.
    func openAll(_ names: String...) {
        for name in names {
            tabs.openFile("/w/\(name).ts", pin: true)
        }
    }

    /// The names in the strip without ".ts": "*" for a preview, "!" for unsaved edits, "^" for a pinned tab.
    var names: [String] { names(of: tabs.groups.focused) }

    /// The names of each group in one text, in the order of the layout.
    var strips: [String] { tabs.groups.groups.map { names(of: $0).joined(separator: " ") } }

    private func names(of group: EditorGroup) -> [String] {
        group.tabs.map { tab in
            FilePath.split(tab.path).name.replacingOccurrences(of: ".ts", with: "") + (tab.isPreview ? "*" : "")
                + (tab.isDirty ? "!" : "") + (tab.isPinned ? "^" : "")
        }
    }

    /// The next question, which has to come.
    func question() async -> WindowDialogs.Question? {
        _ = await eventually { dialogs.active != nil }
        return dialogs.active
    }

    func message(of question: WindowDialogs.Question?) -> String? {
        if case .confirm(let confirm)? = question?.kind { confirm.message } else { nil }
    }

    func answer(_ question: WindowDialogs.Question?, _ isYes: Bool) {
        if let question {
            dialogs.answer(question.id, with: isYes ? .confirmed : nil)
        }
    }

    /// What is saved of a workspace.
    func savedPaths(_ workspaceId: String) -> [String] {
        settings.state.openTabs[workspaceId]?.paths ?? []
    }

    /// Saves tabs of a workspace as an earlier start did.
    func save(_ paths: [String], active: String? = nil, for workspaceId: String) {
        let group = TabSession.Group(tabs: paths.map { TabSession.Tab(path: $0) }, active: active)
        settings.update { $0.openTabs.save(TabSession([group]), for: workspaceId) }
    }
}
