import Foundation
import Testing

@testable import NibtreeKit

/// Clicks, keys and Select Opened File.
@MainActor
@Suite("Files store: clicks and keys", .timeLimit(.minutes(2)))
struct FilesStoreKeysTests {
    @MainActor
    private final class Opened {
        var files: [String] = []
        private var shown: String?

        /// As the tabs do it: the file in the editor is this one now.
        func show(_ path: String, in files: FilesStore) {
            shown = path
            files.host.tabs.openedFile = { [weak self] in self?.shown }
            files.follow(openedFile: path)
        }
    }

    /// The folder "/w" with a.txt, b.txt, c.txt and the closed folder "deep é/down".
    private func open() async throws -> (StorePlayer, FilesStore, Opened) {
        let player = try StorePlayer(holds: false)
        player.folders = ["/w": []]
        player.entries = [
            "/w": Samples.entries("deep é/", "a.txt", "b.txt", "c.txt"), "/w/deep é": Samples.entries("down/"),
            "/w/deep é/down": Samples.entries("日本.md"),
        ]
        let files = FilesStore(workspace: player.store, refreshDelay: .milliseconds(100))
        let opened = Opened()
        files.openFile = { [weak files] path, pin in
            opened.files.append(pin ? "\(path) pinned" : path)
            if let files {
                opened.show(path, in: files)
            }
        }
        await player.store.open(folderPath: "/w")
        files.show()
        #expect(await eventually { files.unfinished == nil && files.shownEntries.count == 4 })
        return (player, files, opened)
    }

    private func entry(_ path: String, _ files: FilesStore) throws -> TreeEntry {
        try #require(files.shownEntries.first { $0.path == path })
    }

    private func picked(_ files: FilesStore) -> [String] {
        files.selection.shown(in: files.shownEntries.map { PathKey($0.path) }).map(\.path)
    }

    @Test("a click opens a file, a double click in a tab that stays; Cmd and Shift only select")
    func clicks() async throws {
        let (player, files, opened) = try await open()
        defer { player.stop() }
        let (first, second) = (try entry("/w/a.txt", files), try entry("/w/b.txt", files))
        files.click(first, command: false, shift: false)
        #expect(opened.files == ["/w/a.txt"])
        #expect(files.openedFile == "/w/a.txt")
        // The tree selects before it tells of a click.
        files.setFocus("/w/b.txt")
        files.select(["/w/a.txt", "/w/b.txt"])
        files.click(second, command: true, shift: false)
        #expect(opened.files.count == 1)
        #expect(picked(files) == ["/w/a.txt", "/w/b.txt"])
        #expect(files.selection.anchor == PathKey("/w/b.txt"))
        files.extendSelection(by: 1)
        #expect(picked(files) == ["/w/b.txt", "/w/c.txt"])
        files.extendSelection(by: 1)
        #expect(picked(files) == ["/w/b.txt", "/w/c.txt"])
        files.click(first, command: false, shift: true)
        #expect(opened.files.count == 1)
        files.openPinned(second)
        #expect(opened.files.last == "/w/b.txt pinned")
        // It is part of the selection, which stays.
        #expect(picked(files) == ["/w/b.txt", "/w/c.txt"])
    }

    @Test("Return is a click on the row with the keyboard, and nothing without one")
    func returnKey() async throws {
        let (player, files, opened) = try await open()
        defer { player.stop() }
        #expect(!files.activateFocused())
        files.setFocus("/w/deep é")
        files.select(["/w/deep é"])
        #expect(files.activateFocused())
        #expect(await eventually { files.shownEntries.count == 5 })
        #expect(files.activateFocused())
        #expect(files.shownEntries.count == 4)
        files.setFocus("/w/c.txt")
        #expect(files.activateFocused())
        #expect(opened.files == ["/w/c.txt"])
        files.setFocus("/w/gone")
        #expect(!files.activateFocused())
    }

    @Test("Select Opened File opens the folders down to it")
    func openedFile() async throws {
        let (player, files, opened) = try await open()
        defer { player.stop() }
        #expect(!files.hasOpenedFile)
        #expect(await files.findOpenedFile() == nil)
        opened.show("/elsewhere/a.txt", in: files)
        #expect(!files.hasOpenedFile)
        opened.show("/w/deep é/down/日本.md", in: files)
        #expect(files.hasOpenedFile)
        #expect(await files.findOpenedFile() == "/w/deep é/down/日本.md")
        #expect(files.shownEntries.count == 6)
        #expect(player.notes.isEmpty)
    }

    @Test("a file that is not listed is told, with the reason")
    func notListed() async throws {
        let (player, files, opened) = try await open()
        defer { player.stop() }
        opened.show("/w/deep é/zz.txt", in: files)
        #expect(await files.findOpenedFile() == nil)
        #expect(player.notes.last?.title == "zz.txt is not in the list")
        #expect(player.notes.last?.detail == "Its folder could not be read.")
        player.entries["/w/deep é"] = (0...5000).map {
            DirEntry(name: "\($0)", isDir: false, ignored: false, isRepo: false)
        }
        await files.refresh()
        #expect(files.isTruncated(try entry("/w/deep é", files)))
        #expect(await files.findOpenedFile() == nil)
        let reason = "Its folder has more than 5000 entries, and only the first 5000 are shown."
        #expect(player.notes.last?.detail == reason)
    }

    @Test("a scene's click, by the end of the row's path")
    func scenes() async throws {
        let (player, files, opened) = try await open()
        defer { player.stop() }
        #expect(files.isReady(toClick: "w/b.txt"))
        #expect(!files.isReady(toClick: "down"))
        try files.click("w/b.txt")
        #expect(opened.files == ["/w/b.txt"])
        #expect(files.shownWords == ["deep é", "a.txt", "b.txt", "c.txt"])
        #expect(throws: SceneProblem.self) { try files.click("txt") }
    }
}
