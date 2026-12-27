import Foundation
import Testing

@testable import NibtreeKit

/// Find in Files, symbols and Replace in Files on the real core and a real disk.
@MainActor
@Suite("Find and replace on the real core", .serialized, .timeLimit(.minutes(5)))
struct RealReplaceTests {
    @MainActor
    private struct Window {
        let store: WorkspaceStore
        let texts: FilesInEditor
        let popups: WindowPopups
        let folder: String

        init(_ folder: String) async throws {
            let store = WorkspaceStore(
                client: try RealCore.client(), windowLabel: "replace \(UUID().uuidString)",
                scanDelay: .milliseconds(200))
            let tabs = TabsStore(workspace: store, settings: SettingsStore(client: store.client))
            self.store = store
            self.folder = folder
            texts = FilesInEditor(tabs: tabs, makeText: PlainText.make)
            texts.connect(dialogs: WindowDialogs()) { _, _ in nil }
            popups = WindowPopups(texts: texts)
            await store.open(folderPaths: [folder])
        }

        func close() {
            popups.close()
            store.close()
            store.client.releaseWindow(store.windowLabel)
        }

        func search(_ tab: SearchTab, _ query: String) throws -> SearchEverywhere {
            popups.close()
            popups.openSearch(tab, isReplaceOpen: tab == .text)
            guard case .searchEverywhere(let popup)? = popups.current else {
                throw SceneProblem("Search Everywhere is not open")
            }
            popup.query = query
            return popup
        }

        /// Counts, says yes and waits for the end. `meanwhile` runs while the question is open.
        func replaceAll(_ query: String, _ replacement: String, meanwhile: () async throws -> Void = {}) async throws {
            let popup = try search(.text, query)
            popup.replacement = replacement
            try #require(await eventually { popup.canReplace && !popup.isBusy })
            popup.replace(in: .everyFile)
            try #require(await eventually { texts.host.dialogs.active != nil })
            try await meanwhile()
            texts.host.dialogs.answer(try #require(texts.host.dialogs.active).id, with: .confirmed)
            try #require(await eventually { popup.replaceTurn == 1 })
        }

        func type(_ words: String, in path: String) async throws {
            texts.tabs.openFile(path, pin: true)
            try #require(await eventually { texts.editor(of: path)?.text != nil })
            (texts.editor(of: path)?.text as? PlainText)?.type(words)
            try #require(texts.unsavedPaths.contains(path))
        }

        func onDisk(_ name: String) throws -> String {
            String(decoding: try Data(contentsOf: URL(fileURLWithPath: "\(folder)/\(name)")), as: UTF8.self)
        }
    }

    private func newFolder(_ files: [String: String]) async throws -> String {
        let folder = try await RealCore.newFolder(try RealCore.client())
        for (name, text) in files {
            try RealCore.write(text, to: "\(folder)/\(name)")
        }
        return folder
    }

    @Test("the replies have no field that Swift lacks")
    func replies() async throws {
        let client = try RealCore.client()
        let folder = try await newFolder([
            "cart.ts": "export class Cart {\n  add(item) {}\n}\n", "ro.ts": "Cart\n",
        ])
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: "\(folder)/ro.ts")
        var symbols = ReplyCheck("symbol_search_query")
        var found = 0
        for _ in 0..<200 where found == 0 {
            found = try await symbols.run(
                client,
                ["workspaceRoots": [folder], "query": "Cart.add", "scope": SymbolScope.members, "limit": 5],
                as: SymbolSearchResults.self
            ).items.count
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(found == 1 && symbols.problems == [])
        var outline = ReplyCheck("document_symbols")
        let read = try await outline.run(
            client, ["filePath": "/x/cart.ts", "text": "class A {\n  b() {}\n}\n"], as: OutlineResult.self)
        #expect(read.supported && read.items.map(\.name) == ["A", "b"] && outline.problems == [])
        var replace = ReplyCheck("replace_in_files", leftOut: ["error": "the pattern works", "failed": "none fails"])
        let request = ReplaceRequest(
            query: "Cart", options: TextSearchOptions(), replacement: "", target: .everyFile, skipPaths: [],
            preview: true)
        let count = try await replace.run(
            client, ["workspaceRoots": [folder], "replaceId": SearchNumbers.next(), "request": request],
            as: ReplaceOutcome.self)
        #expect(count.replacements == 1 && count.skipped.map(\.reason) == [.readOnly] && replace.problems == [])
    }

    @Test("a line leads to its match, behind an emoji and Arabic, and in one of 10,000 letters")
    func places() async throws {
        let window = try await Window(
            newFolder([
                "arabic.txt": "x\n\u{645}\u{631} \u{1F600} needle\n",
                "long.txt": String(repeating: "x", count: 9000) + " needle " + String(repeating: "y", count: 992),
            ]))
        defer { window.close() }
        let popup = try window.search(.text, "needle")
        #expect(await eventually { popup.rows.count == 4 && !popup.isBusy })
        var places: [String: TextPlace?] = [:]
        for row in popup.rows {
            guard case .textLine(let line) = row else {
                continue
            }
            places[FilePath.split(line.path).name] = popup.pick(row)?.place
            let units = Array(line.text.text.utf16)
            #expect(line.text.ranges.map { String(decoding: units[$0], as: UTF16.self) } == ["needle"])
            #expect(units.count < 300)
        }
        #expect(places["arabic.txt"] == TextPlace(line: 2, column: 7))
        #expect(places["long.txt"] == TextPlace(line: 1, column: 9002))
    }

    @Test("replaces in all but the files that must stay, byte by byte")
    func replaces() async throws {
        let folder = try await newFolder([
            "plain.txt": "a word\nWord b\n", "windows.txt": "word\r\ntwo word word\r\nthree", "open.txt": "word\n",
            "dirty.txt": "word\n", "other.txt": "word\n", "late.txt": "word\n", "readonly.txt": "word\n",
        ])
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: "\(folder)/readonly.txt")
        try FileManager.default.createSymbolicLink(
            atPath: "\(folder)/link.txt", withDestinationPath: "\(folder)/plain.txt")
        let window = try await Window(folder)
        let second = try await Window(folder)
        defer {
            window.close()
            second.close()
        }
        window.popups.replace.unsavedPaths = { window.texts.unsavedPaths + second.texts.unsavedPaths }
        try await window.type("1", in: "\(folder)/dirty.txt")
        try await second.type("1", in: "\(folder)/other.txt")
        try await window.replaceAll("word", "$1 ") {
            try await window.type("1", in: "\(folder)/late.txt")
            try RealCore.write("new\nword\n", to: "\(folder)/plain.txt")
        }
        #expect(try window.onDisk("plain.txt") == "new\n$1 \n")
        #expect(try window.onDisk("windows.txt") == "$1 \r\ntwo $1  $1 \r\nthree")
        #expect(try window.onDisk("open.txt") == "$1 \n")
        for name in ["dirty.txt", "other.txt", "late.txt", "readonly.txt"] {
            #expect(try window.onDisk(name) == "word\n", "\(name)")
        }
        let target = try FileManager.default.destinationOfSymbolicLink(atPath: "\(folder)/link.txt")
        #expect(target == "\(folder)/plain.txt")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder).count == 8)
    }

    @Test("a dirty file that its tab has through a linked folder stays")
    func linked() async throws {
        let folder = try await newFolder(["plain.txt": "word\n"])
        try FileManager.default.createDirectory(atPath: "\(folder)/real", withIntermediateDirectories: true)
        try RealCore.write("word\n", to: "\(folder)/real/a.txt")
        try FileManager.default.createSymbolicLink(
            atPath: "\(folder)/linked", withDestinationPath: "\(folder)/real")
        let window = try await Window(folder)
        defer { window.close() }
        try await window.type("1", in: "\(folder)/linked/a.txt")
        try await window.replaceAll("word", "x")
        #expect(try window.onDisk("real/a.txt") == "word\n")
        #expect(try window.onDisk("plain.txt") == "x\n")
    }

    @Test("a search over the messy demo ends, and can be stopped", .enabled(if: RealCore.messyDemo != nil))
    func demo() async throws {
        let window = try await Window(try #require(RealCore.messyDemo))
        defer { window.close() }
        let popup = try window.search(.text, "export")
        #expect(await eventually { !popup.isBusy && popup.status.hasPrefix("Showing the first 2,000 matches") })
        #expect(popup.rows.filter(\.isSelectable).count == 2000)
        popup.query = "File number"
        popup.switchTo(.symbols)
        popup.query = "render"
        #expect(await eventually { popup.rows.contains { $0.isSelectable } && !popup.isBusy })
        popup.switchTo(.text)
        popup.query = "File number 2999"
        #expect(await eventually { !popup.isBusy && popup.status == "1 match in 1 file" })
    }
}
