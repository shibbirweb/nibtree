import AppKit
import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI
import Testing

@testable import NibtreeScreens

/// The Files panel in real windows. Its rules are tested in the kit.
@MainActor
@Suite("Files panel", .serialized, .timeLimit(.minutes(3)))
struct FilesPanelTests {
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<1000 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    /// One folder with a file, whatever is asked for.
    private func openWindow() async throws -> MainWindow {
        let listing = #"[{"dirPath":"","stamp":"1","unchanged":false,"truncated":false,"error":null,"entries":"#
            + #"[{"name":"neu é.ts","isDir":false,"ignored":false,"isRepo":false}]}]"#
        let client = CoreClient(
            transport: AnsweringCore([
                "open_workspace": #"{"root":"/x/é","name":"é","repos":[]}"#, "list_directories": listing,
            ]))
        try client.start()
        let window = MainWindow(
            named: "Files", client: client, windowLabel: "files \(UUID().uuidString)", isPicture: true)
        window.orderFrontRegardless()
        await window.store.open(folderPath: "/x/é")
        return window
    }

    @Test("Cmd+B's command shows and hides the panel, which reads only while it shows")
    func command() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.settings.update { $0.hidePanel(.files) }
        try await wait { window.files.shownWords.isEmpty }
        let isChecked = { MenuState(window.menuInputs)[.viewFilesPanel]?.isChecked }
        #expect(isChecked() == false)
        window.commands.run(.viewFilesPanel)
        #expect(isChecked() == true)
        try await wait { window.files.shownWords == ["neu é.ts"] }
        window.commands.run(.viewFilesPanel)
        #expect(isChecked() == false)
        try await wait { window.files.shownWords.isEmpty }
    }

    @Test("the panel keeps its rows when it moves to the other side")
    func moves() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.settings.update { $0.showPanel(.files) }
        try await wait { window.files.shownWords == ["neu é.ts"] }
        window.settings.update { $0.moveActivity(.files, to: .leftTop) }
        #expect(window.settings.state.leftPanel == .files)
        try await Task.sleep(for: .milliseconds(500))
        #expect(window.files.shownWords == ["neu é.ts"])
    }

    @Test("a file that opens is the opened one, until its folder closes")
    func openedFile() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.settings.update { $0.showPanel(.files) }
        try await wait { window.files.shownWords == ["neu é.ts"] }
        try window.files.click("neu é.ts")
        #expect(window.files.openedFile == "/x/é/neu é.ts")
        #expect(window.files.hasOpenedFile)
        window.commands.run(.fileCloseFolder)
        #expect(!window.files.hasOpenedFile)
    }

    @Test("View > File Icons sets the level")
    func iconCommands() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let levels: [(CommandId, FileIconMode)] = [
            (.viewFileIconsMaterial, .material), (.viewFileIconsMinimal, .minimal), (.viewFileIconsOff, .off),
        ]
        for (command, mode) in levels {
            window.commands.run(command)
            #expect(window.settings.preferences[Preferences.fileIcons] == mode)
            #expect(MenuState(window.menuInputs)[command]?.isChecked == true)
        }
    }

    @Test("the icon sets are found, and every color of the Minimal set is one of the theme")
    func icons() {
        #expect(FileIcons.bundled == nil)
        for icon in [FileIcon.picture("rust"), .glyph("code", .orange)] {
            #expect(FileManager.default.fileExists(atPath: FileIcons.folder.appendingPathComponent(icon.path).path))
        }
        for tone in FileIconTone.allCases {
            #expect(GMColorToken(rawValue: tone.token) != nil, "\(tone)")
        }
        let picture = FileIcons.folder.appendingPathComponent("minimal/code.svg")
        #expect(FileIcons.view(of: .glyph("code", .orange)) == .mask(picture, tone: .warning))
    }

    @Test(
        "the messy demo in a small window: folders open down to a deep file, light and dark",
        .enabled(if: AppCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"),
        arguments: [NSAppearance.Name.aqua, .darkAqua])
    func messyDemo(appearance: NSAppearance.Name) async throws {
        let demo = try #require(AppCore.messyDemo)
        let window = MainWindow(
            named: "Demo", client: try AppCore.client(), windowLabel: "files \(UUID().uuidString)", isPicture: true)
        defer { window.close() }
        window.appearance = NSAppearance(named: appearance)
        window.setContentSize(MainWindow.smallestSize)
        window.orderFrontRegardless()
        window.settings.update { $0.showPanel(.files) }
        await window.store.open(folderPath: demo)
        try await wait { window.files.shownWords.contains("apps") }
        let root = try #require(window.store.folders.first).root
        window.openFile("\(root)/apps/web/plain/one/two/tool/tool.ts")
        #expect(await window.files.findOpenedFile() != nil)
        #expect(window.files.shownWords.contains("tool.ts"))
        try await wait { window.unfinished == nil }
        try await Task.sleep(for: .milliseconds(500))
        #expect(try WindowPicture.draw(window).pixelsWide == 1920)
    }
}
