import AppKit
import NibtreeKit
import Testing

@testable import NibtreeScreens

/// A real window with the messy demo open. The pictures that CI keeps are the scenes of `native/scenes`.
@MainActor
@Suite(
    "Main window on the messy demo", .serialized, .timeLimit(.minutes(5)),
    .enabled(if: AppCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
struct MessyDemoWindowTests {
    private func openWindow(_ folderPath: String, appearance: NSAppearance.Name) async throws -> MainWindow {
        let label = "demo \(UUID().uuidString)"
        let window = MainWindow(
            named: "Demo", client: try AppCore.client(), windowLabel: label, isPicture: true)
        window.appearance = NSAppearance(named: appearance)
        window.orderFrontRegardless()
        await window.store.open(folderPath: folderPath)
        return window
    }

    /// Draws the window's content as it is once SwiftUI has caught up.
    private func picture(of window: MainWindow) async throws -> NSBitmapImageRep {
        try await Task.sleep(for: .milliseconds(700))
        return try WindowPicture.draw(window)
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
        let large = try await picture(of: window)
        #expect(large.pixelsWide == 2800)
        #expect(large.pixelsHigh == 1760)
        #expect(panelColors(large, scale: 2) > 10)

        // The longest names in the header, in the smallest window.
        let long = try #require(window.store.repositories.first { $0.name.hasPrefix("a-repository-with") })
        await window.store.setActiveRepository(root: long.root)
        window.setContentSize(MainWindow.smallestSize)
        let small = try await picture(of: window)
        #expect(small.pixelsWide == 1920)
        #expect(panelColors(small, scale: 2) > 10)
    }

    @Test("a folder without a repository, and one that is gone")
    func otherFolders() async throws {
        let demo = try #require(AppCore.messyDemo)
        let window = try await openWindow("\(demo)/zz plain folder", appearance: .aqua)
        defer { window.close() }
        #expect(window.store.repositories.isEmpty)
        let empty = try await picture(of: window)
        #expect(panelColors(empty, scale: 2) > 2)
        await window.store.open(folderPath: "\(demo)/gone")
        #expect(window.store.problem?.title == "Could not open gone")
        let failed = try await picture(of: window)
        #expect(panelColors(failed, scale: 2) > 2)
    }
}
