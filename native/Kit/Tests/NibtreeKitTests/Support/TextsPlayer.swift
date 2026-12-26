import Foundation

@testable import NibtreeKit

/// A window whose tabs have texts, on a core and a disk that the test plays: "/w" with a.ts and b.ts of two lines.
@MainActor
final class TextsPlayer {
    let window: TabsPlayer
    let texts: FilesInEditor
    /// Where a save goes; nil cancels it. And what each was asked with.
    var place: String?
    var asked: [String] = []

    var player: StorePlayer { window.player }
    var tabs: TabsStore { window.tabs }

    init(_ folders: [String] = ["/w"], settings change: (SettingsStore) -> Void = { _ in }) async throws {
        window = try await TabsPlayer([])
        for name in ["a", "b"] {
            window.player.disk["/w/\(name).ts"] = DiskText(text: "one\ntwo\n")
        }
        change(window.settings)
        texts = FilesInEditor(
            tabs: window.tabs, unsaved: UnsavedStore(client: window.player.store.client, delay: .milliseconds(20)),
            makeText: PlainText.make)
        texts.leaveLimit = .milliseconds(500)
        // All tests of the stores share the main thread, so keeping a text may take long. Past this limit the store
        // asks what to do, and a test that expects no question would wait for its answer.
        texts.keepLimit = .seconds(60)
        texts.connect(dialogs: window.dialogs) { [weak self] folder, name in
            self?.asked.append("\(folder ?? "") \(name)")
            return self?.place
        }
        if !folders.isEmpty {
            await window.open(folders)
        }
    }

    func stop() {
        window.stop()
    }

    /// Opens a file of "/w" in a tab that stays, and gives its text once it is there.
    @discardableResult
    func open(_ name: String) async throws -> PlainText {
        tabs.openFile("/w/\(name)", pin: true)
        return try await text(of: "/w/\(name)")
    }

    func text(of tabPath: String) async throws -> PlainText {
        _ = await eventually { texts.editor(of: tabPath)?.text != nil }
        guard let text = texts.editor(of: tabPath)?.text as? PlainText else {
            throw SceneProblem("No text for \(tabPath)")
        }
        return text
    }

    func file(_ name: String) throws -> FileStore {
        guard let file = texts.file(at: "/w/\(name)") else {
            throw SceneProblem("No file \(name)")
        }
        return file
    }

    func onDisk(_ name: String) -> String? { player.disk["/w/\(name)"]?.text }

    var notes: [String] { player.notes.map(\.title) }

    /// The watcher tells that files of the repository "/w" changed.
    func touch() throws {
        try player.repoChanged(Samples.repo("/w"))
    }

    /// Answers the question that is open or comes, and gives its message.
    @discardableResult
    func answer(_ isYes: Bool) async -> String? {
        let question = await window.question()
        window.answer(question, isYes)
        return window.message(of: question)
    }
}
