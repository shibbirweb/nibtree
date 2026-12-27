#if DEBUG
import AppKit
import NibtreeKit

extension TestTools {
    /// Tools go to the window that was in front last. While the app is tried it stays behind all others, so none of its
    /// windows ever comes to the front.
    static let windows = McpTool(
        "test_window", "Pick Window", in: "App", .writes,
        "Makes a window of the app the one that tools act on, in the order they were made. For tests of the app only.",
        McpSchema.object(
            [
                "number": McpSchema.whole("1 for the first window.", least: 1),
                "folderPath": McpSchema.path("A folder to open in it."),
            ], needs: ["number"])
    ) { window, arguments in
        let number = try arguments.neededWhole("number", in: 1...100)
        let windows = windowsOfApp()
        guard windows.indices.contains(number - 1) else {
            throw McpToolError("There are \(windows.count) windows")
        }
        let picked = windows[number - 1]
        try await picked.client.windowFocused(picked.windowLabel)
        if let folderPath = try arguments.text("folderPath") {
            await picked.store.open(folderPath: folderPath)
        }
        return .object(["label": .string(picked.windowLabel)])
    }

    /// AppKit's own list has the front one first; their numbers grow.
    @MainActor
    private static func windowsOfApp() -> [MainWindow] {
        NSApplication.shared.windows.compactMap { $0 as? MainWindow }.filter(\.isVisible)
            .sorted { $0.windowNumber < $1.windowNumber }
    }
}
#endif
