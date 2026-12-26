@testable import NibtreeKit

/// A Files panel on a core that the test plays, with a disk of a few files, and what its questions are answered.
@MainActor
struct OpenFiles {
    let player: StorePlayer
    let files: FilesStore
    let tabs: TabsStore
    let dialogs = WindowDialogs()

    /// "/w" with src/lib/a.ts, src/b.ts, docs and README.md, all open. `delay` is how long a write waits for the
    /// watcher.
    init(_ folders: [String] = ["/w"], delay: Duration = .seconds(60)) async throws {
        player = try StorePlayer(holds: false)
        player.folders = ["/w": [Samples.repo("/w")], "/v": []]
        player.entries = [
            "/w": Samples.entries("docs/", "src/", "README.md"), "/w/src": Samples.entries("lib/", "b.ts"),
            "/w/src/lib": Samples.entries("a.ts"), "/w/docs": [], "/v": Samples.entries("v.txt"),
        ]
        player.store.writeDelay = delay
        files = FilesStore(workspace: player.store, refreshDelay: .milliseconds(100))
        files.host.dialogs = dialogs
        tabs = TabsStore(workspace: player.store, settings: SettingsStore(client: player.store.client))
        tabs.dialogs = dialogs
        tabs.serve(files)
        await player.store.open(folderPaths: folders)
        files.show()
        await rest()
        files.setExpanded(folders + ["/w/src", "/w/src/lib", "/w/docs"])
        await rest()
    }

    func rest() async {
        // A change of the workspace is seen a moment after it.
        try? await Task.sleep(for: .milliseconds(50))
        _ = await eventually { files.unfinished == nil }
    }

    var rows: [String] { files.shownEntries.map(\.path) }
    var selected: Set<String> { Set(files.selection.paths.map(\.path)) }
    var titles: [String] { player.notes.map(\.title) }

    func entry(_ path: String) -> TreeEntry {
        files.shownEntries.first { $0.path == path } ?? TreeEntry(name: "no row", path: path)
    }

    func entries(_ paths: String...) -> [TreeEntry] { paths.map { entry($0) } }

    /// The next question, which has to come.
    func question() async -> WindowDialogs.Question? {
        _ = await eventually { dialogs.active != nil }
        return dialogs.active
    }

    /// Answers it: a text to type, "" for yes, nil for "cancelled". Returns the question.
    @discardableResult
    func answer(_ text: String?) async -> WindowDialogs.Question? {
        let question = await question()
        if let question {
            let answer = text.map { $0.isEmpty ? WindowDialogs.Answer.confirmed : .typed(PromptAnswer(text: $0)) }
            dialogs.answer(question.id, with: answer)
        }
        return question
    }
}
