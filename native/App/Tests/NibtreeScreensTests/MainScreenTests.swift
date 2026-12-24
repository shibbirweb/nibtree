import AppKit
import SwiftUI
import Testing

@testable import NibtreeScreens

@MainActor
@Suite("Main screen")
struct MainScreenTests {
    @Test("opens at its size and keeps a smallest one", arguments: [NSAppearance.Name.aqua, .darkAqua])
    func windowSizes(appearanceName: NSAppearance.Name) throws {
        let window = MainWindow(named: "Test")
        window.appearance = NSAppearance(named: appearanceName)
        window.layoutIfNeeded()
        let content = try #require(window.contentView)
        #expect(window.contentMinSize == NSSize(width: 960, height: 600))
        #expect(content.frame.size == NSSize(width: 1400, height: 880))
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
        let screen = MainScreen()
            .frame(width: MainWindow.smallestSize.width, height: MainWindow.smallestSize.height)
            .environment(\.colorScheme, colorScheme)
        let image = try #require(ImageRenderer(content: screen).cgImage)
        #expect(image.width == 960)
        #expect(image.height == 600)
        let pixel = try #require(NSBitmapImageRep(cgImage: image).colorAt(x: 4, y: 4))
        #expect(pixel.alphaComponent == 1)
        return try #require(pixel.usingColorSpace(.sRGB)).brightnessComponent
    }
}
