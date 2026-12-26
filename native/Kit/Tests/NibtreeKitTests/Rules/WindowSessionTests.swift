import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `src/lib/windows/windowSession.test.ts`. A malformed session file is the core's to check here.
@Suite("Window session")
struct WindowSessionTests {
    private func start(_ folderPaths: [String], _ workspaceFile: String? = nil) -> WindowStart {
        WindowStart(label: "window-2", open: WindowContent(folderPaths: folderPaths, workspaceFile: workspaceFile))
    }

    @Test("opens the window's own folders or workspace file")
    func ownFolders() {
        #expect(start(["/a"]).step(launchPath: "/launch") == .folders(["/a"]))
        let file = start(["/a"], "/w.code-workspace").step(launchPath: nil)
        #expect(file == .workspaceFile("/w.code-workspace", folderPaths: ["/a"]))
    }

    @Test("shows the welcome screen for a new empty window")
    func empty() {
        #expect(start([]).step(launchPath: "/launch") == .welcome)
    }

    @Test("uses the command line, else the last session, for the main window's usual start")
    func usual() {
        #expect(WindowStart.usual.label == "main")
        #expect(WindowStart.usual.step(launchPath: "/launch") == .launch("/launch"))
        #expect(WindowStart.usual.step(launchPath: nil) == .session)
    }

    @Test("names the window after its workspace")
    func title() {
        #expect(WindowTitle.text(workspaceName: "git-merger") == "git-merger")
        #expect(WindowTitle.text(workspaceName: "  ") == "Nibtree Native")
        #expect(WindowTitle.text(workspaceName: nil) == "Nibtree Native")
    }

    @Test("reads the core's answers, and not one of another shape")
    func answers() throws {
        let json = #"{"label":"main","open":null,"position":null,"size":{"width":1200.0,"height":800}}"#
        let read = try CoreJSON.decode(WindowStart.self, from: Data(json.utf8))
        #expect(read == WindowStart(label: "main", size: WindowSize(width: 1200, height: 800)))
        let bad = Data(#"{"label":3}"#.utf8)
        #expect(throws: DecodingError.self) { try CoreJSON.decode(WindowStart.self, from: bad) }
    }
}

@Suite("Window places")
struct WindowPlacesTests {
    /// The first screen is 1440 by 900 points.
    private static let height = 900.0

    @Test(
        "counts from the top left as the current app, and back",
        arguments: [
            // On the first screen: its top left corner, and somewhere in it.
            (WindowBounds(x: 0, y: 100, width: 1000, height: 800), 0.0),
            (WindowBounds(x: 40, y: 40, width: 1200, height: 800), 60.0),
            // On a screen above it, below it, and left of it.
            (WindowBounds(x: 100, y: 1000, width: 1000, height: 700), -800.0),
            (WindowBounds(x: 100, y: -900, width: 1000, height: 700), 1100.0),
            (WindowBounds(x: -1800, y: 150, width: 1000, height: 700), 50.0),
        ])
    func flips(frame: WindowBounds, top: Double) {
        let inBook = WindowPlaces.inBook(frame: frame, firstScreenHeight: Self.height)
        #expect(inBook == WindowBounds(x: frame.x, y: top, width: frame.width, height: frame.height))
        let back = WindowPlaces.frame(
            position: WindowPosition(x: inBook.x, y: inBook.y),
            size: WindowSize(width: inBook.width, height: inBook.height), firstScreenHeight: Self.height)
        #expect(back == frame)
    }
}
