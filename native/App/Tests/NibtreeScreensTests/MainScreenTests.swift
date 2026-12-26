import AppKit
import NibtreeKit
import SwiftUI
import Testing

@testable import NibtreeScreens

@MainActor
@Suite("Main screen")
struct MainScreenTests {
    @Test("opens at its size and keeps a smallest one", arguments: [NSAppearance.Name.aqua, .darkAqua])
    func windowSizes(appearanceName: NSAppearance.Name) throws {
        let window = MainWindow(named: "Test", client: CoreClient(transport: SilentCore()))
        defer { window.close() }
        window.appearance = NSAppearance(named: appearanceName)
        window.layoutIfNeeded()
        let content = try #require(window.contentView)
        #expect(window.contentMinSize == NSSize(width: 960, height: 600))
        #expect(content.frame.size == NSSize(width: 1400, height: 880))
    }

    @Test("keeps the window buttons where the current app has them, also after a new size and title")
    func windowButtons() throws {
        let window = MainWindow(named: "Test", client: CoreClient(transport: SilentCore()))
        defer { window.close() }
        try expectButtonsInPlace(of: window)
        window.setContentSize(MainWindow.smallestSize)
        try expectButtonsInPlace(of: window)
        window.setContentSize(NSSize(width: 1100, height: 700))
        try expectButtonsInPlace(of: window)
    }

    private func expectButtonsInPlace(of window: NSWindow) throws {
        window.layoutIfNeeded()
        let close = try #require(window.standardWindowButton(.closeButton))
        let minimize = try #require(window.standardWindowButton(.miniaturizeButton))
        let zoom = try #require(window.standardWindowButton(.zoomButton))
        let titleBar = try #require(close.superview?.superview)
        #expect(close.frame.minX == 14)
        #expect(minimize.frame.minX > close.frame.maxX)
        #expect(zoom.frame.minX - minimize.frame.minX == minimize.frame.minX - close.frame.minX)
        #expect(titleBar.frame.height == close.frame.height + 23.5)
        #expect(titleBar.frame.maxY == window.frame.height)
    }

    @Test("fills the window in its theme's color, also under the title bar")
    func themeColors() throws {
        let light = try brightness(in: .light)
        let dark = try brightness(in: .dark)
        #expect(light > 0.8)
        #expect(dark < 0.4)
    }

    /// How bright the screen's top left corner is, from 0 to 1.
    private func brightness(in colorScheme: ColorScheme) throws -> CGFloat {
        try corner(in: colorScheme).brightnessComponent
    }

    @Test("draws in the color themes of the settings, the one for light and the one for dark")
    func otherThemes() throws {
        let light = try corner(in: .light)
        let dark = try corner(in: .dark)
        let change = { (settings: SettingsStore) in
            settings.set(Preferences.lightColorTheme, to: "solarized-light")
            settings.set(Preferences.darkColorTheme, to: "high-contrast-dark")
        }
        #expect(try corner(in: .light, change) != light)
        #expect(try corner(in: .dark, change) != dark)
    }

    /// The color of the screen's top left corner.
    private func corner(in colorScheme: ColorScheme, _ change: (SettingsStore) -> Void = { _ in }) throws -> NSColor {
        let client = CoreClient(transport: SilentCore())
        let settings = SettingsStore(client: client)
        change(settings)
        let screen = MainScreen(store: WorkspaceStore(client: client), settings: settings)
            .frame(width: MainWindow.smallestSize.width, height: MainWindow.smallestSize.height)
            .environment(\.colorScheme, colorScheme)
        let image = try #require(ImageRenderer(content: screen).cgImage)
        #expect(image.width == 960)
        #expect(image.height == 600)
        let pixel = try #require(NSBitmapImageRep(cgImage: image).colorAt(x: 4, y: 4))
        #expect(pixel.alphaComponent == 1)
        return try #require(pixel.usingColorSpace(.sRGB))
    }
}
