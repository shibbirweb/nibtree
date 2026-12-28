import Foundation
import Testing

@testable import NibtreeKit

/// Staging, discarding and ignoring on the real core, compared with what git says and with the disk. The repositories
/// are made here, never those of the messy demo, which other tests count.
@MainActor
@Suite("Changes on the real core", .serialized, .timeLimit(.minutes(5)))
struct RealChangesTests {
    /// Names that git quotes, or reads as a pattern or an option.
    private static let names = [
        "café.txt", "tab\there.txt", "quote\"d.txt", "-dash.txt", "a*.txt", ":colon.txt", "[id].ts", "sp ace.txt",
    ]
    /// What those patterns match.
    private static let others = ["ab.txt", "colon.txt", "i.ts"]

    @MainActor
    private struct Window {
        let store: WorkspaceStore
        let changes = ChangesStore()
        let folder: String

        /// A folder with repositories, by their names, each with a commit of these files.
        init(_ repositories: [String], files: [String]) async throws {
            let client = try RealCore.client()
            folder = try await RealCore.newFolder(client)
            for name in repositories {
                let root = "\(folder)/\(name)"
                try FileManager.default.createDirectory(atPath: root, withIntermediateDirectories: true)
                try runGit(["-C", root, "init", "-q", "-b", "main"])
                try runGit(["-C", root, "config", "user.name", "Test Person"])
                try runGit(["-C", root, "config", "user.email", "test@example.com"])
                for file in files {
                    try RealCore.write("base\n", to: "\(root)/\(file)")
                }
                try runGit(["-C", root, "add", "-A"])
                try runGit(["-C", root, "commit", "-q", "--allow-empty", "-m", "base"])
            }
            store = WorkspaceStore(
                client: client, windowLabel: "changes \(UUID().uuidString)", scanDelay: .milliseconds(200))
            await store.open(folderPath: folder)
            changes.connect(to: store)
        }

        func close() {
            store.close()
            store.client.releaseWindow(store.windowLabel)
        }

        func root(_ name: String) throws -> String {
            try #require(store.repositories.first { $0.name == name }).root
        }

        func write(_ text: String, _ name: String, in repository: String) throws {
            try RealCore.write(text, to: "\(try root(repository))/\(name)")
        }

        func text(_ name: String, in repository: String) throws -> String? {
            let data = FileManager.default.contents(atPath: "\(try root(repository))/\(name)")
            return data.map { String(decoding: $0, as: UTF8.self) }
        }

        /// The files of a group, once the store has a fresh status.
        func files(_ group: ChangeGroup, in repository: String) async throws -> [FileStatus] {
            let root = try root(repository)
            await store.readStatus(of: root)
            return RepoSection(repo: try #require(store.repositories.first { $0.root == root }),
                status: store.statuses[root]).files(in: group)
        }

        /// What git says, "M  a.ts" for example.
        func git(_ repository: String) throws -> [String] {
            let data = try runGit([
                "--no-optional-locks", "-C", try root(repository), "status", "--porcelain", "-z",
                "--untracked-files=all",
            ])
            return String(decoding: data, as: UTF8.self).split(separator: "\0").map(String.init).sorted()
        }

        /// Discards and answers the question. `meanwhile` runs while it is open.
        @discardableResult
        func discard(
            _ files: [FileStatus], in repository: String, meanwhile: () throws -> Void = {}
        ) async throws -> String {
            let root = try root(repository)
            let running = Task { await changes.discard(files, in: root) }
            try #require(await eventually { changes.host.dialogs.active != nil })
            let question = try #require(changes.host.dialogs.active)
            try meanwhile()
            changes.host.dialogs.answer(question.id, with: .confirmed)
            await running.value
            guard case .confirm(let confirm) = question.kind else {
                return ""
            }
            return confirm.message
        }
    }

    @Test("stages, unstages and discards names that git quotes or reads as patterns, and nothing else")
    func names() async throws {
        let window = try await Window(["one", "two"], files: Self.names + Self.others)
        defer { window.close() }
        #expect(window.store.activeRepository?.name == "one")
        for name in Self.names + Self.others {
            try window.write("changed\n", name, in: "two")
        }
        let all = try await window.files(.unstaged, in: "two")
        let named = all.filter { file in Self.names.contains { WorkspacePaths.isSame($0, file.path) } }
        #expect(named.count == Self.names.count)
        let root = try window.root("two")

        await window.changes.stage(named, in: root)
        #expect(try window.git("two") == (Self.names.map { "M  \($0)" } + Self.others.map { " M \($0)" }).sorted())
        await window.changes.unstage(try await window.files(.staged, in: "two"), in: root)
        #expect(try window.git("two") == (Self.names + Self.others).map { " M \($0)" }.sorted())
        let message = try await window.discard(named, in: "two")
        #expect(message == "Unstaged changes in 8 files in two will be lost. This cannot be undone.")
        #expect(try window.git("two") == Self.others.map { " M \($0)" }.sorted())
        for name in Self.names {
            #expect(try window.text(name, in: "two") == "base\n", "\(name)")
        }
        #expect(try window.git("one").isEmpty)
        #expect(window.store.activeRepository?.name == "one")
        #expect(window.changes.workedIn == root)
    }

    @Test("unstages a whole rename, and keeps what was changed again after staging")
    func renames() async throws {
        let window = try await Window(["one"], files: ["old.ts", "both.ts", "gone.ts"])
        defer { window.close() }
        let root = try window.root("one")
        // Words of its own, or git takes the new file for another one of the same content.
        try window.write("old words\n", "old.ts", in: "one")
        try runGit(["-C", root, "commit", "-q", "-am", "words"])
        try runGit(["-C", root, "mv", "old.ts", "new.ts"])
        try window.write("staged\n", "both.ts", in: "one")
        try runGit(["-C", root, "add", "both.ts"])
        try window.write("later\n", "both.ts", in: "one")
        try runGit(["-C", root, "rm", "-q", "--cached", "gone.ts"])
        let staged = try await window.files(.staged, in: "one")
        #expect(staged.contains { $0.path == "new.ts" && $0.origPath == "old.ts" })

        let both = try await window.files(.unstaged, in: "one").filter { $0.path == "both.ts" }
        try await window.discard(both, in: "one")
        #expect(try window.text("both.ts", in: "one") == "staged\n")

        await window.changes.unstage(try await window.files(.staged, in: "one"), in: root)
        #expect(try window.git("one") == [" D old.ts", " M both.ts", "?? new.ts"])
        #expect(try window.text("gone.ts", in: "one") == "base\n")
    }

    @Test("a file that was committed or staged while the question was open is not deleted")
    func meanwhile() async throws {
        let window = try await Window(["one"], files: ["a.ts"])
        defer { window.close() }
        let root = try window.root("one")
        for name in ["new.ts", "staged.ts", "left.ts"] {
            try window.write("new\n", name, in: "one")
        }
        let files = try await window.files(.unstaged, in: "one")
        #expect(files.count == 3)
        let message = try await window.discard(files, in: "one") {
            try runGit(["-C", root, "add", "new.ts"])
            try runGit(["-C", root, "commit", "-q", "-m", "from a terminal"])
            try runGit(["-C", root, "add", "staged.ts"])
        }
        #expect(message.contains("3 untracked files will be deleted."))
        #expect(try window.text("new.ts", in: "one") == "new\n")
        #expect(try window.text("staged.ts", in: "one") == "new\n")
        #expect(try window.text("left.ts", in: "one") == nil)
        #expect(try window.git("one") == ["A  staged.ts"])
    }

    @Test("discards links and files without rights, and leaves what a link leads to and a repository inside")
    func links() async throws {
        let window = try await Window(["one"], files: ["a.ts"])
        defer { window.close() }
        let root = try window.root("one")
        let disk = FileManager.default
        try disk.createDirectory(atPath: "\(window.folder)/outside", withIntermediateDirectories: true)
        try RealCore.write("kept\n", to: "\(window.folder)/outside/kept.ts")
        try disk.createSymbolicLink(atPath: "\(root)/link", withDestinationPath: "\(window.folder)/outside")
        try disk.createSymbolicLink(atPath: "\(root)/broken", withDestinationPath: "nowhere")
        try disk.removeItem(atPath: "\(root)/a.ts")
        try disk.createSymbolicLink(atPath: "\(root)/a.ts", withDestinationPath: "link")
        try disk.createDirectory(atPath: "\(root)/plain/inner", withIntermediateDirectories: true)
        try RealCore.write("x\n", to: "\(root)/plain/loose.ts")
        try runGit(["-C", "\(root)/plain/inner", "init", "-q"])
        try RealCore.write("mine\n", to: "\(root)/plain/inner/mine.ts")

        let files = try await window.files(.unstaged, in: "one")
        #expect(files.map(\.path) == ["a.ts", "broken", "link", "plain/loose.ts"])
        #expect(files.first?.unstaged == .typechange)
        try await window.discard(files, in: "one")
        #expect(try window.text("a.ts", in: "one") == "base\n")
        #expect((try? disk.destinationOfSymbolicLink(atPath: "\(root)/broken")) == nil)
        #expect((try? disk.destinationOfSymbolicLink(atPath: "\(root)/link")) == nil)
        #expect(disk.fileExists(atPath: "\(window.folder)/outside/kept.ts"))
        #expect(!disk.fileExists(atPath: "\(root)/plain/loose.ts"))
        #expect(disk.fileExists(atPath: "\(root)/plain/inner/mine.ts"))
    }

    @Test("without a commit: stages and unstages; a lock makes git fail, which is told, and nothing is lost")
    func failing() async throws {
        let window = try await Window(["one"], files: [])
        defer { window.close() }
        let root = try window.root("one")
        try runGit(["-C", root, "update-ref", "-d", "HEAD"])
        try window.write("new\n", "a.ts", in: "one")
        await window.changes.stage(try await window.files(.unstaged, in: "one"), in: root)
        #expect(try window.git("one") == ["A  a.ts"])
        await window.changes.unstage(try await window.files(.staged, in: "one"), in: root)
        #expect(try window.git("one") == ["?? a.ts"])

        var notes: [WorkspaceNote] = []
        window.store.onNote = { notes.append($0) }
        try RealCore.write("", to: "\(root)/.git/index.lock")
        await window.changes.stage(try await window.files(.unstaged, in: "one"), in: root)
        #expect(notes.first?.title == "Stage failed")
        #expect(notes.first?.detail?.contains("index.lock") == true)
        #expect(try window.git("one") == ["?? a.ts"])
        #expect(!window.changes.isBusy)
    }

    @Test("three thousand files: the question counts them, and only the picked repository changes")
    func many() async throws {
        let tracked = (0..<1000).map { "t\($0).ts" }
        let window = try await Window(["one"], files: tracked)
        defer { window.close() }
        for name in tracked + (0..<2000).map({ "u\($0).ts" }) {
            try window.write("changed\n", name, in: "one")
        }
        let files = try await window.files(.unstaged, in: "one")
        #expect(files.count == 3000)
        let message = try await window.discard(files, in: "one")
        #expect(
            message == "Unstaged changes in 3000 files will be lost. 2000 untracked files will be deleted. "
                + "This cannot be undone.")
        #expect(try window.git("one").isEmpty)
    }

    @Test("ignores a tracked file, takes it out of git after a yes, and leaves it on the disk")
    func ignoring() async throws {
        let window = try await Window(["one"], files: ["debug.log", "a.ts"])
        defer { window.close() }
        let root = try window.root("one")
        let menu = try #require(IgnoreMenu(repoRoot: root, path: "debug.log", isDir: false))
        let running = Task { await window.changes.ignore(menu.choices[0], in: .gitignore, of: root) }
        try #require(await eventually { window.changes.host.dialogs.active != nil })
        window.changes.host.dialogs.answer(try #require(window.changes.host.dialogs.active).id, with: .confirmed)
        await running.value
        #expect(try window.text(".gitignore", in: "one") == "/debug.log\n")
        #expect(try window.text("debug.log", in: "one") == "base\n")
        #expect(try window.git("one") == ["?? .gitignore", "D  debug.log"])

        var opened: [String] = []
        window.changes.host.openFile = { opened.append($0) }
        await window.changes.editIgnoreFile(of: root)
        #expect(opened == ["\(root)/.gitignore"])
    }

    @Test("adds the file on the screen to git, and the menu bar knows its state")
    func addToGit() async throws {
        let window = try await Window(["one"], files: [])
        defer { window.close() }
        let path = "\(try window.root("one"))/café.ts"
        try RealCore.write("new\n", to: path)
        _ = try await window.files(.unstaged, in: "one")
        #expect(window.store.menuFile(at: path)?.isUntracked == true)
        await window.changes.addToGit(path)
        #expect(try window.git("one") == ["A  café.ts"])
        #expect(window.store.menuFile(at: path)?.isUnstaged == false)
        #expect(window.store.menuFile(at: "/elsewhere/a.ts") == nil)
    }
}
