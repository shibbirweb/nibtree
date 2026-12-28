import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI
import Testing

@testable import NibtreeScreens

/// The Files panel's menus, and the Edit menu's items while the tree has the keyboard. The items are asked as AppKit
/// asks them; no key and no click is sent.
@MainActor
@Suite("Files panel commands", .serialized, .timeLimit(.minutes(2)))
struct FilesCommandsTests {
    /// A window that counts as the one in front, as the tests' app is not.
    private final class FrontWindow: NSWindow {
        override var canBecomeKey: Bool { true }
        override var isKeyWindow: Bool { true }
    }

    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<500 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    private func client() throws -> CoreClient {
        let listing = #"[{"dirPath":"","stamp":"1","unchanged":false,"truncated":false,"error":null,"entries":["#
            + #"{"name":"src","isDir":true,"ignored":false,"isRepo":false},"#
            + #"{"name":"neu é.ts","isDir":false,"ignored":false,"isRepo":false}]}]"#
        let client = CoreClient(
            transport: AnsweringCore([
                "open_workspace": #"{"root":"/x/é","name":"é","repos":[]}"#, "list_directories": listing,
            ]))
        try client.start()
        return client
    }

    private func openWindow() async throws -> MainWindow {
        let window = MainWindow(
            named: "Files", client: try client(), windowLabel: "files \(UUID().uuidString)", isPicture: true)
        window.orderFrontRegardless()
        window.settings.update { $0.showPanel(.files) }
        await window.store.open(folderPath: "/x/é")
        try await wait { window.files.shownWords.count == 2 }
        return window
    }

    /// Whoever would do what a menu item without a target says: the first in the responder chain that can.
    private func target(of action: Selector, in window: NSWindow) -> NSObject? {
        var responder = window.firstResponder
        while let next = responder {
            if let target = next.supplementalTarget(forAction: action, sender: nil) as? NSObject {
                return target
            }
            if next.responds(to: action) {
                return next
            }
            responder = next.nextResponder
        }
        return nil
    }

    @Test("a row's menu, and Cut and Rename from it")
    func menus() async throws {
        let window = try await openWindow()
        defer { window.close() }
        try window.openFileMenu("neu é.ts", at: CGPoint(x: 400, y: 200))
        #expect(window.menuWords.first == "Open")
        #expect(window.menuWords.contains("Reveal in Finder"))
        try window.chooseItem("Cut")
        #expect(window.chrome.contextMenu == nil)
        try await wait { window.files.clipboard.mode == .cut }
        try window.openFileMenu("src", at: CGPoint(x: 400, y: 200))
        #expect(window.menuWords.first == "Expand")
        try window.chooseItem("Rename...")
        try await wait { window.dialogs.active?.title == "Rename Folder" }
        #expect(throws: SceneProblem.self) { try window.chooseItem("Cut") }
    }

    @Test("Show in Changes, Reveal in Finder and Copy Path do what the window can")
    func windowItems() async throws {
        let window = try await openWindow()
        let (reveal, copy) = (SystemActions.reveal, SystemActions.copy)
        defer {
            (SystemActions.reveal, SystemActions.copy) = (reveal, copy)
            window.close()
        }
        var asked: [String] = []
        SystemActions.reveal = { path in
            asked.append("reveal \(path)")
            return false
        }
        SystemActions.copy = { text in
            asked.append("copy \(text)")
            return true
        }
        try window.openFileMenu("src", at: .zero)
        try window.chooseItem("Reveal in Finder")
        try await wait { window.messages.notifications.list.entries.count == 1 }
        #expect(window.messages.notifications.list.entries.first?.title == "Reveal in Finder failed")
        try window.openFileMenu("src", at: .zero)
        try window.chooseItem("Copy Relative Path")
        try await wait { asked.count == 2 }
        #expect(asked == ["reveal /x/é/src", "copy src"])
    }

    @Test("the setting for drops is the window's")
    func setting() async throws {
        let window = try await openWindow()
        defer { window.close() }
        #expect(window.files.host.asksBeforeMoving())
        window.settings.set(Preferences.confirmDragAndDrop, to: false)
        #expect(!window.files.host.asksBeforeMoving())
    }

    @Test("Edit > Cut, Copy and Paste reach the tree while it has the keyboard, and a text field while that has it")
    func editMenu() async throws {
        let (core, label) = (try client(), "edit \(UUID().uuidString)")
        let store = WorkspaceStore(client: core, windowLabel: label)
        let settings = SettingsStore(client: core, windowLabel: label)
        let files = FilesStore(workspace: store)
        await store.open(folderPath: "/x/é")
        let panel = FilesPanel(
            store: store, files: files, changes: ChangesStore(), settings: settings, chrome: WindowChrome(),
            messages: WindowMessages(store: store, settings: settings), addFolder: {})
        let window = FrontWindow(
            contentRect: CGRect(x: 0, y: 0, width: 300, height: 400), styleMask: [.titled], backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: panel.nibtreeTheme())
        window.orderFrontRegardless()
        defer {
            window.orderOut(nil)
            store.close()
        }
        try await wait { files.shownWords.count == 2 }
        files.selectOnly("/x/é/neu é.ts")
        files.host.focusTree()
        let copy = #selector(NSText.copy(_:))
        try await wait { target(of: copy, in: window) != nil }
        for (action, mode) in [(copy, FileClipboard.Mode.copy), (#selector(NSText.cut(_:)), .cut)] {
            let hearer = try #require(target(of: action, in: window))
            _ = hearer.perform(action, with: nil)
            try await wait { files.clipboard.mode == mode }
        }
        #expect(target(of: #selector(NSText.paste(_:)), in: window) != nil)

        let field = NSTextField(string: "a name")
        window.contentView?.addSubview(field)
        #expect(window.makeFirstResponder(field))
        #expect(target(of: copy, in: window) is NSTextView)
    }
}
