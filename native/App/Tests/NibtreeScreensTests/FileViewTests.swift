import AppKit
import NibtreeKit
import NibtreeUI
import Testing

@testable import NibtreeScreens

/// The texts behind the tabs in real windows. Their rules are tested in the kit.
@MainActor
@Suite("File view", .serialized, .timeLimit(.minutes(5)))
struct FileViewTests {
    private let looks = TakenLooks()

    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<1000 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    private func newFolder(_ files: [String: String]) throws -> String {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("texts é 日本 \(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, text) in files {
            try Data(text.utf8).write(to: folder.appendingPathComponent(name))
        }
        return folder.path
    }

    private func openWindow(_ folderPath: String) async throws -> MainWindow {
        let window = MainWindow(
            named: "Texts", client: try AppCore.client(), windowLabel: "texts \(UUID().uuidString)",
            isPicture: true, shareLook: looks.use)
        window.orderFrontRegardless()
        await window.store.open(folderPath: folderPath)
        try await wait { window.tabs.unfinished == nil }
        return window
    }

    /// Opens a file and gives its text view's document.
    private func open(_ name: String, _ window: MainWindow) async throws -> EditorDocument {
        let path = "\(try #require(window.store.folders.first).root)/\(name)"
        window.openFile(path, pin: true)
        try await wait { window.texts.file(at: path)?.editor.text != nil }
        return try #require(window.texts.file(at: path)?.editor.text as? EditorDocument)
    }

    private func type(_ words: String, into document: EditorDocument) {
        document.apply([TextChange(from: 0, to: 0, insert: words)])
    }

    @Test("an edit shows in the menu and the status bar, a save writes, and Undo is there after another tab")
    func edits() async throws {
        let folder = try newFolder(["a.ts": "one\r\ntwo", "b.ts": "b\n"])
        defer { try? FileManager.default.removeItem(atPath: folder) }
        let window = try await openWindow(folder)
        defer { window.close() }
        let state = { MenuState(window.menuInputs) }
        let document = try await open("a.ts", window)
        #expect(!state().isEnabled(.fileSave) && state().isEnabled(.fileRevert))
        document.code.selection = 1..<5
        let editor = try #require(window.texts.editor(of: window.tabs.shown))
        #expect(editor.place.text == "Ln 2, Col 2 (4 selected, 2 lines)")
        type("zero\n", into: document)
        #expect(editor.place.line == 3)
        #expect(state().isEnabled(.fileSave))
        _ = try await open("b.ts", window)
        window.commands.run(.windowPreviousTab)
        try await Task.sleep(for: .milliseconds(100))
        window.commands.run(.fileSave)
        try await wait { !state().isEnabled(.fileSave) }
        #expect(try Data(contentsOf: URL(fileURLWithPath: "\(folder)/a.ts")) == Data("zero\r\none\r\ntwo".utf8))
        // The same text view as before the other tab.
        #expect(window.texts.editor(of: window.tabs.shown)?.text === document)
        #expect(document.code.selection == 6..<10)
    }

    @Test("a change outside keeps the line at the top, and a log at its end is followed")
    func reload() async throws {
        let lines = (0..<500).map { "line \($0)\n" }.joined()
        let folder = try newFolder(["a.txt": lines])
        defer { try? FileManager.default.removeItem(atPath: folder) }
        let window = try await openWindow(folder)
        defer { window.close() }
        let document = try await open("a.txt", window)
        try await wait { document.code.topLine != nil }
        document.code.show(top: 100)
        document.reload(TextChange(from: 0, to: 0, insert: "new\nnew\n"))
        #expect(abs((document.code.topLine ?? 0) - 102) < 0.1)
        document.code.showEnd()
        document.reload(TextChange(from: document.length, to: document.length, insert: lines))
        #expect(document.code.isAtEnd)
        #expect((document.code.topLine ?? 0) > 500)
    }

    @Test("a window with an unsaved text closes once it is kept, and the text is there in the next one")
    func closes() async throws {
        let folder = try newFolder(["a.txt": "one\n"])
        defer { try? FileManager.default.removeItem(atPath: folder) }
        let client = try AppCore.client()
        let controller = WindowController(client: client, shareLook: looks.use)
        let window = try await openWindow(folder)
        type("mine ", into: try await open("a.txt", window))
        window.commands.run(.fileNewFile)
        try await wait { window.texts.editor(of: window.tabs.shown)?.text != nil }
        #expect(!controller.windowShouldClose(window))
        try await wait { !window.isVisible }

        let next = try await openWindow(folder)
        defer { next.close() }
        #expect(next.tabs.all.filter(\.isDirty).count == 1)
        #expect(try await open("a.txt", next).text == "mine one\n")
        let saved = await next.texts.file(at: try #require(next.tabs.shown))?.save()
        #expect(saved == true)
        #expect(!next.texts.mustFinish)
    }

    @Test(
        "the messy demo: texts of every kind, light and dark, large and small",
        .enabled(if: AppCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"),
        arguments: [NSAppearance.Name.aqua, .darkAqua])
    func messyDemo(appearance: NSAppearance.Name) async throws {
        let demo = try #require(AppCore.messyDemo)
        let window = try await openWindow("\(demo)/projekte & ünïcode/atlas – 日本語 🌳 [v2.0]")
        defer { window.close() }
        window.appearance = NSAppearance(named: appearance)
        let root = try #require(window.store.folders.first).root
        let names = [
            "src/four-thousand-lines.ts", "assets/one-megabyte.txt", "empty file.txt", "docs/windows-lines.txt",
            "文件夹/子 文件夹/日本語の名前.txt", "assets/data.bin", "docs/deleted.md", "assets/pixel.png",
        ]
        for name in names {
            window.openFile("\(root)/\(name)")
            window.setContentSize(name.hasPrefix("src") ? MainWindow.defaultSize : MainWindow.smallestSize)
            try await wait { window.unfinished == nil }
            try await Task.sleep(for: .milliseconds(200))
            #expect(try WindowPicture.draw(window).pixelsWide > 0, "\(name)")
        }
        #expect(window.tabs.all.allSatisfy { !$0.isDirty })
    }
}
