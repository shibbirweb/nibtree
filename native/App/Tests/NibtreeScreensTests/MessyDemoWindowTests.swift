import AppKit
import NibtreeKit
import Testing

@testable import NibtreeScreens

/// A real window with the messy demo open. Its pictures are kept by CI, as `ImageRenderer` cannot draw a scroll view.
@MainActor
@Suite(
    "Main window on the messy demo", .serialized, .timeLimit(.minutes(5)),
    .enabled(if: AppCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
struct MessyDemoWindowTests {
    private func openWindow(_ folderPath: String, appearance: NSAppearance.Name) async throws -> MainWindow {
        let label = "demo \(UUID().uuidString)"
        let window = MainWindow(named: "Demo", client: try AppCore.client(), windowLabel: label)
        window.appearance = NSAppearance(named: appearance)
        window.orderFrontRegardless()
        await window.store.open(folderPath: folderPath)
        return window
    }

    /// Draws the window's content as it is once SwiftUI has caught up, and keeps it as a PNG file.
    private func picture(of window: MainWindow, named name: String) async throws -> NSBitmapImageRep {
        try await Task.sleep(for: .milliseconds(700))
        window.layoutIfNeeded()
        let content = try #require(window.contentView)
        let picture = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: picture)
        if let folder = AppCore.pictures {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            let png = try #require(picture.representation(using: .png, properties: [:]))
            try png.write(to: URL(fileURLWithPath: "\(folder)/\(name).png"))
        }
        return picture
    }

    /// How many different colors the side panel shows: letters and words make many, an empty panel one or two.
    private func panelColors(_ picture: NSBitmapImageRep, scale: Int) -> Int {
        var colors: Set<String> = []
        for y in stride(from: 100 * scale, to: 500 * scale, by: 3) {
            for x in stride(from: 10 * scale, to: 200 * scale, by: 3) {
                if let color = picture.colorAt(x: x, y: y) {
                    colors.insert("\(color.redComponent) \(color.greenComponent) \(color.blueComponent)")
                }
            }
        }
        return colors.count
    }

    @Test("shows the changes of every repository", arguments: [NSAppearance.Name.aqua, .darkAqua])
    func changes(appearance: NSAppearance.Name) async throws {
        let demo = try #require(AppCore.messyDemo)
        let window = try await openWindow(demo, appearance: appearance)
        defer { window.close() }
        #expect(window.store.repositories.count == 11)
        #expect(window.store.problem == nil)
        let name = appearance == .aqua ? "light" : "dark"
        let large = try await picture(of: window, named: "messy-demo-\(name)")
        let scale = large.pixelsWide / Int(MainWindow.defaultSize.width)
        #expect(panelColors(large, scale: max(1, scale)) > 10)

        // The longest names in the header, in the smallest window.
        let long = try #require(window.store.repositories.first { $0.name.hasPrefix("a-repository-with") })
        await window.store.setActiveRepository(root: long.root)
        window.setContentSize(MainWindow.smallestSize)
        _ = try await picture(of: window, named: "messy-demo-\(name)-small-long-name")
    }

    @Test("a folder without a repository, and one that is gone")
    func otherFolders() async throws {
        let demo = try #require(AppCore.messyDemo)
        let window = try await openWindow("\(demo)/zz plain folder", appearance: .aqua)
        defer { window.close() }
        #expect(window.store.repositories.isEmpty)
        _ = try await picture(of: window, named: "no-repository")
        await window.store.open(folderPath: "\(demo)/gone")
        #expect(window.store.problem?.title == "Could not open gone")
        _ = try await picture(of: window, named: "folder-gone")
    }
}
