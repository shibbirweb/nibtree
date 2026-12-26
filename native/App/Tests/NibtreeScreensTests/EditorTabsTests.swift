import AppKit
import NibtreeKit
import NibtreeUI
import Testing

@testable import NibtreeScreens

/// The tabs in real windows. Their rules are tested in the kit.
@MainActor
@Suite("Editor tabs", .serialized, .timeLimit(.minutes(3)))
struct EditorTabsTests {
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<1000 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    private func openWindow(_ answers: [String: String] = [:]) async throws -> MainWindow {
        let folder = ["open_workspace": #"{"root":"/x/é","name":"é","repos":[]}"#]
        let client = CoreClient(transport: AnsweringCore(folder.merging(answers) { $1 }))
        try client.start()
        let window = MainWindow(
            named: "Tabs", client: client, windowLabel: "tabs \(UUID().uuidString)", isPicture: true)
        window.orderFrontRegardless()
        await window.store.open(folderPath: "/x/é")
        return window
    }

    private func paths(_ window: MainWindow) -> [String] { window.tabs.all.map(\.path) }

    @Test("Close Tab closes the tab, then nothing: the window stays; Reopen Closed Tab brings it back")
    func closeTab() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let state = { MenuState(window.menuInputs) }
        #expect(!state().isEnabled(.fileCloseTab))
        window.openFile("/x/é/a.ts", pin: true)
        #expect(state().isEnabled(.fileCloseTab) && !state().isEnabled(.fileReopenClosedTab))
        window.commands.run(.fileCloseTab)
        try await wait { paths(window).isEmpty }
        window.commands.run(.fileCloseTab)
        try await Task.sleep(for: .milliseconds(50))
        #expect(window.isVisible)
        #expect(state().isEnabled(.fileReopenClosedTab))
        window.commands.run(.fileReopenClosedTab)
        try await wait { paths(window) == ["/x/é/a.ts"] }
    }

    @Test("Next Tab, Previous Tab and Pin Tab")
    func otherCommands() async throws {
        let window = try await openWindow()
        defer { window.close() }
        for name in ["a", "b", "c"] {
            window.openFile("/x/é/\(name).ts", pin: true)
        }
        window.commands.run(.windowNextTab)
        #expect(window.tabs.shown == "/x/é/a.ts")
        window.commands.run(.windowPreviousTab)
        #expect(window.tabs.shown == "/x/é/c.ts")
        window.commands.run(.windowPinTab)
        #expect(paths(window) == ["/x/é/c.ts", "/x/é/a.ts", "/x/é/b.ts"])
        #expect(MenuState(window.menuInputs)[.windowPinTab]?.text == "Unpin Tab")
        window.commands.run(.windowPinTab)
        #expect(!window.tabs.isPinned("/x/é/c.ts"))
    }

    @Test("Cmd+W in the welcome screen does nothing, as in the current app")
    func welcome() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.commands.run(.fileCloseFolder)
        #expect(!MenuState(window.menuInputs).isEnabled(.fileCloseTab))
        window.commands.run(.fileCloseTab)
        try await Task.sleep(for: .milliseconds(50))
        #expect(window.isVisible)
    }

    @Test("a tab's icon, tooltip and marks")
    func looks() {
        let file = NEditorTabData(
            EditorTab(path: "/x/é.ts", isPreview: true), TabLabel(name: "é.ts", hint: "x"))
        #expect(file.icon == .file && file.preview && file.hint == "x" && !file.mono)
        #expect(file.title == "/x/é.ts (preview: double-click to keep open)")
        let commit = NEditorTabData(EditorTab(path: "commit:abcd1234@/x"), TabLabel(name: "abcd1234", hint: nil))
        #expect(commit.icon == .commit && commit.mono)
        let icons: [(String, String)] = [
            ("git-reflog:%2Fx", "undo"), ("git-fileHistory:%2Fx|a", "history"), ("terminal:1", "terminal"),
            ("git-compare:%2Fx|a|main", "git-compare"), ("branches-changes:%2Fx", "git-compare"),
        ]
        for (path, icon) in icons {
            let data = NEditorTabData(EditorTab(path: path), TabLabel(name: "", hint: nil))
            #expect(data.icon?.rawValue == icon, "\(path)")
        }
    }

    @Test("the tabs of the last time come back, the pinned ones first")
    func session() async throws {
        let session = #"{"/x/é":{"tabs":[{"path":"/x/é/a.ts"},{"path":"/x/é/b.ts","pinned":true}],"#
            + #""active":"/x/é/a.ts"}}"#
        let window = try await openWindow([
            "load_config": #"{"openTabs":\#(session)}"#, "files_exist": "[true,true]",
        ])
        defer { window.close() }
        try await wait { paths(window) == ["/x/é/b.ts", "/x/é/a.ts"] }
        #expect(window.tabs.shown == "/x/é/a.ts")
    }

    @Test(
        "the messy demo: names of every kind in one row, in rows and as a title, light and dark",
        .enabled(if: AppCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"),
        arguments: [NSAppearance.Name.aqua, .darkAqua])
    func messyDemo(appearance: NSAppearance.Name) async throws {
        let demo = try #require(AppCore.messyDemo)
        let window = MainWindow(
            named: "Demo", client: try AppCore.client(), windowLabel: "tabs \(UUID().uuidString)", isPicture: true)
        defer { window.close() }
        window.appearance = NSAppearance(named: appearance)
        window.setContentSize(MainWindow.smallestSize)
        window.orderFrontRegardless()
        await window.store.open(folderPath: demo)
        let root = try #require(window.store.folders.first).root
        try await wait { window.tabs.unfinished == nil }
        for path in window.tabs.all.map(\.path) {
            await window.tabs.close([path])
        }
        let atlas = "projekte & ünïcode/atlas – 日本語 🌳 [v2.0]"
        let files = SceneFilesOfDemo(atlas: atlas).paths
        for path in files {
            window.openFile("\(root)/\(path)", pin: true)
        }
        #expect(paths(window).count == files.count)
        #expect(window.tabs.shownWords.filter { $0 == ".gitignore" }.count == 2)
        for path in paths(window) {
            #expect(await !window.tabs.isGone(path), "\(path)")
        }
        #expect(await window.tabs.isGone("\(root)/\(atlas)/docs/deleted.md"))
        // One row, then rows, then the other look: whatever the settings hold, each of them is drawn.
        for (isWrapped, isRounded) in [(false, true), (true, true), (true, false)] {
            window.settings.set(Preferences.wrapTabs, to: isWrapped)
            window.settings.set(Preferences.roundedPanels, to: isRounded)
            try await Task.sleep(for: .milliseconds(200))
            #expect(try WindowPicture.draw(window).pixelsWide == 1920)
        }
    }
}

/// Files of the messy demo with names that are hard to show.
private struct SceneFilesOfDemo {
    let atlas: String

    var paths: [String] {
        ["apps/web/README.md", "apps/web/.gitignore"]
            + [
                ".gitignore", "🎉 emoji 👩‍👩‍👧 name.txt", "文件夹/子 文件夹/日本語の名前.txt", "docs/café naïve über.md",
                "with spaces/ leading and  double spaces.txt", "[brackets] {and} (more)/[id] (copy 1).tsx",
                "-starts-with-a-dash.txt", "empty file.txt",
            ].map { "\(atlas)/\($0)" }
    }
}
