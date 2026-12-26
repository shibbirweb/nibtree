import AppKit
import NibtreeKit
import NibtreeUI
import Testing

@testable import NibtreeScreens

/// The split editor and sleeping tabs in real windows. Their rules are tested in the kit.
@MainActor
@Suite("Split editor", .serialized, .timeLimit(.minutes(5)))
struct SplitEditorTests {
    private let looks = TakenLooks()

    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<1000 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    /// A window on a folder with these files. One that `takesKeyboard` is no picture's window.
    private func openWindow(_ files: [String: String], takesKeyboard: Bool = false) async throws -> MainWindow {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("split é \(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, text) in files {
            try Data(text.utf8).write(to: folder.appendingPathComponent(name))
        }
        let window = MainWindow(
            named: "Split", client: try AppCore.client(), windowLabel: "split \(UUID().uuidString)",
            isPicture: !takesKeyboard, shareLook: looks.use)
        window.setContentSize(MainWindow.defaultSize)
        window.orderFrontRegardless()
        await window.store.open(folderPath: folder.path)
        try await wait { window.tabs.unfinished == nil }
        return window
    }

    private func close(_ window: MainWindow) {
        let folder = window.store.folders.first?.root
        window.close()
        if let folder {
            try? FileManager.default.removeItem(atPath: folder)
        }
    }

    private func path(_ name: String, _ window: MainWindow) throws -> String {
        "\(try #require(window.store.folders.first).root)/\(name)"
    }

    private func open(_ name: String, _ window: MainWindow) async throws {
        let path = try path(name, window)
        window.openFile(path, pin: true)
        try await wait { window.texts.file(at: path)?.editor.text != nil }
    }

    /// The text view of a file in a group, once it is on the screen.
    private func pane(_ name: String, _ groupId: Int, _ window: MainWindow) async throws -> NCodePane {
        let path = try path(name, window)
        let find = { (window.texts.file(at: path)?.editor.panes[groupId] as? EditorCodePane)?.code }
        try await wait { find()?.topLine != nil }
        return try #require(find())
    }

    private func names(_ window: MainWindow) -> [[String]] {
        window.tabs.groups.groups.map { $0.tabs.map { FilePath.split($0.path).name + ($0.isDirty ? "!" : "") } }
    }

    private func textViews(in view: NSView?) -> [NSTextView] {
        guard let view else {
            return []
        }
        return (view as? NSTextView).map { [$0] } ?? view.subviews.flatMap { textViews(in: $0) }
    }

    /// How wide the text on the left is.
    private func leftWidth(_ window: MainWindow) -> CGFloat {
        let scrolls = textViews(in: window.contentView).compactMap(\.enclosingScrollView)
        let left = scrolls.min { $0.convert(CGPoint.zero, to: nil).x < $1.convert(CGPoint.zero, to: nil).x }
        return left?.frame.width ?? 0
    }

    private static let lines = (0..<500).map { "line \($0)\n" }.joined()

    @Test("one file in both groups: typed in turn, saved once, undone, each with its own place")
    func sameFile() async throws {
        let window = try await openWindow(["a.txt": Self.lines])
        defer { close(window) }
        try await open("a.txt", window)
        window.commands.run(.windowSplitRight)
        let (left, right) = (try await pane("a.txt", 0, window), try await pane("a.txt", 1, window))
        #expect(left !== right && left.document === right.document)
        // Part 18's were as wide as they should be and had no height.
        let heights = textViews(in: window.contentView).compactMap { $0.enclosingScrollView?.frame.height }
        #expect(heights.count == 2 && heights.allSatisfy { $0 > 100 })
        right.show(top: 200)
        right.selection = left.document.place(line: 210, column: 0)..<left.document.place(line: 210, column: 4)
        left.selection = 0..<0
        let filePath = try path("a.txt", window)
        let document = try #require(window.texts.file(at: filePath)?.editor.text as? EditorDocument)
        document.apply([TextChange(from: 0, to: 0, insert: "left\n")])
        #expect(names(window) == [["a.txt!"], ["a.txt!"]])
        #expect(abs((right.topLine ?? 0) - 201) < 0.1)
        #expect(left.document.position(of: right.selection.lowerBound).line == 211)
        document.apply([TextChange(from: document.length, to: document.length, insert: "right")])
        #expect((left.topLine ?? 9) < 0.1)
        window.commands.run(.fileSave)
        try await wait { names(window) == [["a.txt"], ["a.txt"]] }
        let onDisk = try String(contentsOfFile: filePath, encoding: .utf8)
        #expect(onDisk == "left\n" + Self.lines + "right")
        right.undo()
        right.undo()
        #expect(document.text == Self.lines)
        #expect(names(window) == [["a.txt!"], ["a.txt!"]])
        #expect(abs((right.topLine ?? 0) - 200) < 0.1)
        right.redo()
        #expect(document.text == "left\n" + Self.lines)
    }

    @Test("the group with the keyboard is the focused one: by a command, by the text itself, and when a group closes")
    func keyboard() async throws {
        let window = try await openWindow(["a.txt": "a\n", "b.txt": "b\n"], takesKeyboard: true)
        defer { close(window) }
        try await open("b.txt", window)
        try await open("a.txt", window)
        window.commands.run(.windowFocusRightGroup)
        #expect(names(window) == [["b.txt", "a.txt"], ["a.txt"]])
        let (left, right) = (try await pane("a.txt", 0, window), try await pane("a.txt", 1, window))
        try await wait { right.hasKeyboard }
        // Neither a click nor a command, as Tab or a script does it (G14).
        left.takeKeyboard()
        try await wait { window.tabs.groups.focusedIndex == 0 }
        let inputs = window.menuInputs.groups
        #expect(inputs.count == 2 && inputs.focusedIndex == 0 && inputs.isEnabled)
        window.commands.run(.windowFocusNextGroup)
        try await wait { right.hasKeyboard && window.tabs.groups.focusedIndex == 1 }
        window.commands.run(.windowCloseGroup)
        try await wait { left.hasKeyboard }
        #expect(names(window) == [["b.txt", "a.txt"]])
        window.commands.run(.windowMoveTabToOtherGroup)
        #expect(names(window) == [["b.txt"], ["a.txt"]])
        let moved = try #require(window.tabs.groups.groups.last)
        let movedPane = try await pane("a.txt", moved.id, window)
        try await wait { movedPane.hasKeyboard }
        await window.tabs.close([try path("a.txt", window)])
        #expect(names(window) == [["b.txt"]])
        let last = try await pane("b.txt", window.tabs.groups.groups[0].id, window)
        try await wait { last.hasKeyboard }
    }

    @Test("eight groups fit in the smallest window, flat and rounded, and a line between them moves")
    func grid() async throws {
        let window = try await openWindow(["a.txt": Self.lines])
        defer { close(window) }
        try await open("a.txt", window)
        window.setContentSize(MainWindow.smallestSize)
        for index in 0..<9 {
            window.commands.run(index % 2 == 0 ? .windowSplitRight : .windowSplitDown)
        }
        #expect(window.tabs.groups.groups.count == 8)
        #expect(!MenuState(window.menuInputs).isEnabled(.windowSplitRight))
        for isRounded in [true, false] {
            window.settings.set(Preferences.roundedPanels, to: isRounded)
            try await Task.sleep(for: .milliseconds(300))
            #expect(try WindowPicture.draw(window).pixelsWide == 1920)
        }
        let before = leftWidth(window)
        window.tabs.setRatio(0.8, at: "", isDone: true)
        try await wait { leftWidth(window) > before + 50 }
        window.tabs.setRatio(0.5, at: "", isDone: true)
        try await wait { abs(leftWidth(window) - before) < 1 }
        window.settings.set(Preferences.splitEditor, to: false)
        try await wait { window.tabs.groups.groups.count == 1 }
        #expect(names(window) == [["a.txt"]])
    }

    @Test("a hidden tab gives its text view back, and comes back at its place; one with edits never does")
    func sleeps() async throws {
        let window = try await openWindow(["a.txt": Self.lines, "b.txt": "b\n", "c.txt": "c\n"])
        defer { close(window) }
        weak var view: NSView?
        weak var document: NCodeDocument?
        try await open("a.txt", window)
        do {
            let pane = try await pane("a.txt", 0, window)
            pane.show(top: 120)
            pane.selection = pane.document.place(line: 125, column: 3)..<pane.document.place(line: 125, column: 3)
            document = pane.document
            view = textViews(in: window.contentView).first
            #expect(view != nil)
        }
        try await open("c.txt", window)
        (window.texts.editor(of: window.tabs.shown)?.text as? EditorDocument)?
            .apply([TextChange(from: 0, to: 0, insert: "mine ")])
        try await open("b.txt", window)
        try await Task.sleep(for: .milliseconds(200))
        window.texts.sleepHiddenTabs(at: .now)
        window.texts.sleepHiddenTabs(at: .now + .seconds(3600))
        let (hidden, edited) = (try path("a.txt", window), try path("c.txt", window))
        #expect(window.texts.file(at: hidden) == nil)
        #expect(window.texts.file(at: edited)?.isDirty == true)
        try await wait { view == nil && document == nil }
        try await open("a.txt", window)
        let again = try await pane("a.txt", 0, window)
        try await wait { abs((again.topLine ?? 0) - 120) < 0.1 }
        #expect(again.document.position(of: again.head).line == 125)
    }

    @Test(
        "the messy demo: a long file twice and one with a hard name, light and dark, large and small",
        .enabled(if: AppCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"),
        arguments: [NSAppearance.Name.aqua, .darkAqua])
    func messyDemo(appearance: NSAppearance.Name) async throws {
        let demo = try #require(AppCore.messyDemo)
        let window = MainWindow(
            named: "Demo", client: try AppCore.client(), windowLabel: "split \(UUID().uuidString)", isPicture: true,
            shareLook: looks.use)
        defer { window.close() }
        window.appearance = NSAppearance(named: appearance)
        window.orderFrontRegardless()
        await window.store.open(folderPath: "\(demo)/projekte & ünïcode/atlas – 日本語 🌳 [v2.0]")
        try await wait { window.tabs.unfinished == nil }
        try await open("src/four-thousand-lines.ts", window)
        window.commands.run(.windowSplitRight)
        window.commands.run(.windowSplitDown)
        try await open("文件夹/子 文件夹/日本語の名前.txt", window)
        for size in [MainWindow.defaultSize, MainWindow.smallestSize] {
            window.setContentSize(size)
            try await wait { window.unfinished == nil }
            try await Task.sleep(for: .milliseconds(300))
            #expect(try WindowPicture.draw(window).pixelsWide == Int(size.width) * 2)
        }
        #expect(window.tabs.all.allSatisfy { !$0.isDirty })
    }
}
