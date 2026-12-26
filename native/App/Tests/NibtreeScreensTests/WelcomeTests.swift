import AppKit
import NibtreeKit
import NibtreeTokens
import NibtreeUI
import Testing

@testable import NibtreeScreens

/// The welcome screen of real windows. The events are sent to the test's own window, never to the system.
@MainActor
@Suite("Welcome screen", .serialized, .timeLimit(.minutes(2)))
struct WelcomeTests {
    @MainActor
    private final class Heard {
        var texts: [String] = []
        var actions: [HeaderMenuItem.Action] = []
    }

    private func openWindow(folders: [String] = ["/x/é", "/x/two", "/x/three"]) throws -> (MainWindow, AnsweringCore) {
        let core = AnsweringCore(["open_workspace": #"{"root":"/x/two","name":"two","repos":[]}"#])
        let client = CoreClient(transport: core)
        try client.start()
        let window = MainWindow(
            named: "Welcome", client: client, windowLabel: "welcome \(UUID().uuidString)", isPicture: false)
        window.appearance = NSAppearance(named: .aqua)
        window.settings.update { $0.recentFolders = folders }
        window.alphaValue = 0
        window.setFrameOrigin(NSPoint(x: -20000, y: -20000))
        window.orderFrontRegardless()
        return (window, core)
    }

    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<500 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    private func field(_ view: NSView?) -> NSTextField? {
        guard let view else {
            return nil
        }
        if let found = view as? NSTextField {
            return found
        }
        for child in view.subviews {
            if let found = field(child) {
                return found
            }
        }
        return nil
    }

    private func typed(in window: NSWindow) -> NSTextView? { window.firstResponder as? NSTextView }

    private func commands(_ items: [NMenuItem]) -> [NMenuCommand] {
        items.compactMap { item in
            if case .command(let command) = item { command } else { nil }
        }
    }

    @Test("the search has the keyboard; its keys pick, stop at the ends, open and remove")
    func keys() async throws {
        let (window, _) = try openWindow()
        defer { window.close() }
        try await wait { typed(in: window) != nil }
        let editor = try #require(typed(in: window))
        let (up, down) = (#selector(NSResponder.moveUp(_:)), #selector(NSResponder.moveDown(_:)))
        editor.doCommand(by: up)
        #expect(window.welcome.selected == 0)
        for expected in [1, 2, 2] {
            editor.doCommand(by: down)
            #expect(window.welcome.selected == expected)
            // The field's keys are given with the next body.
            try await Task.sleep(for: .milliseconds(100))
        }
        editor.doCommand(by: #selector(NSResponder.deleteForward(_:)))
        #expect(window.settings.state.recentFolders == ["/x/é", "/x/two"])
        editor.insertText("two", replacementRange: NSRange(location: NSNotFound, length: 0))
        try await wait { window.welcome.query == "two" }
        try await Task.sleep(for: .milliseconds(100))
        #expect(window.welcome.selected == 0)
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        try await wait { window.store.folders.map(\.root) == ["/x/two"] }
        // Back from the folder it starts anew.
        try await Task.sleep(for: .milliseconds(100))
        window.store.closeWorkspace()
        #expect(window.welcome.query.isEmpty)
    }

    @Test("a window that opens a folder at the start shows no search field before it")
    func start() async throws {
        let client = CoreClient(transport: SilentCore())
        let window = MainWindow(named: "Start", client: client, windowLabel: "start \(UUID().uuidString)")
        defer { window.close() }
        window.alphaValue = 0
        let beginning = Task { await window.begin(.usual, launchPath: "/x") }
        window.orderFrontRegardless()
        try await Task.sleep(for: .milliseconds(300))
        window.layoutIfNeeded()
        #expect(field(window.contentView) == nil)
        beginning.cancel()
    }

    @Test("a project's menu: for one path, for several, and what each item does")
    func menu() throws {
        let (window, _) = try openWindow()
        let (heard, usual) = (Heard(), (SystemActions.copy, SystemActions.reveal))
        defer {
            (SystemActions.copy, SystemActions.reveal) = usual
            window.close()
        }
        SystemActions.copy = { text in
            heard.texts.append(text)
            return true
        }
        SystemActions.reveal = { _ in false }
        window.settings.update { $0.recentWorkspaces = [["/a", "/b é"]] }
        let entries = RecentEntry.all(window.settings.state, besides: nil)
        func items(_ entry: RecentEntry) -> [NMenuCommand] {
            commands(
                WelcomeProjects.items(
                    of: entry, settings: window.settings, messages: window.messages,
                    perform: { heard.actions.append($0) }))
        }
        let several = items(entries[0])
        #expect(
            several.map(\.label) == ["Open", "Open in New Window", "Copy Paths", "Remove from Recent Projects"])
        several.forEach { $0.action() }
        #expect(heard.actions == [.openRecent(entries[0].content), .openRecentInNewWindow(entries[0].content)])
        #expect(heard.texts == ["/a\n/b é"])
        #expect(window.settings.state.recentWorkspaces.isEmpty)
        let one = items(entries[1])
        #expect(one.map(\.label).contains("Reveal in Finder"))
        one.first { $0.label == "Reveal in Finder" }?.action()
        #expect(window.messages.toasts.items.map(\.title) == ["Path copied", "Could not show it"])
        let more = commands(WelcomeProjects.moreItems { heard.actions.append($0) })
        more.forEach { $0.action() }
        #expect(heard.actions.suffix(2) == [.openWorkspaceFile, .openFolderInNewWindow])
    }

    @Test("what is dropped opens, and what is no folder is told")
    func dropped() throws {
        let (window, _) = try openWindow()
        defer { window.close() }
        let heard = Heard()
        WelcomeScreen.open(
            DroppedItems(folderPaths: ["/a", "/b"], filePaths: ["/n.txt"]), messages: window.messages,
            perform: { heard.actions.append($0) })
        #expect(heard.actions == [.openRecent(WindowContent(folderPaths: ["/a", "/b"]))])
        #expect(window.messages.toasts.items.map(\.title) == ["n.txt is not a folder"])
    }

    @Test("every page draws, in the smallest window too, and another page shows something else")
    func pages() async throws {
        let (window, _) = try openWindow()
        defer { window.close() }
        window.setContentSize(MainWindow.smallestSize)
        var pictures: Set<Data> = []
        for page in WelcomePage.allCases {
            window.welcome.page = page
            try await Task.sleep(for: .milliseconds(300))
            pictures.insert(try WindowPicture.png(WindowPicture.draw(window)))
        }
        #expect(pictures.count == 3)
    }

    @Test("the pickers have every theme of their mode, and a swatch for each")
    func themes() {
        let (light, dark) = (ColorThemePicker.groups(isDark: false), ColorThemePicker.groups(isDark: true))
        #expect(light.map(\.label) == ["Light", "High contrast"])
        #expect(dark.map(\.label) == ["Dark", "High contrast"])
        let all = (light + dark).flatMap(\.options)
        #expect(all.count == GMTheme.all.count)
        for theme in all {
            #expect(NThemeSwatchColors(themeId: theme.id) != nil, "\(theme.id)")
        }
        #expect(light.flatMap(\.options).allSatisfy { ColorTheme.pick($0.id, dark: false) == $0.id })
        #expect(dark.flatMap(\.options).allSatisfy { ColorTheme.pick($0.id, dark: true) == $0.id })
    }

    @Test("every project color is one of the library's tiles")
    func tiles() {
        #expect(ProjectColor.allCases.allSatisfy { NAvatar.Color(rawValue: $0.rawValue) != nil })
    }
}
