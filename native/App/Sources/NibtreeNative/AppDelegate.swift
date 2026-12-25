import AppKit
import NibtreeKit
import NibtreeScreens

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let client = CoreClient()
    private lazy var controller = WindowController(client: client)
    private lazy var menuBar = MenuBar(
        window: { [controller] in controller.frontWindow }, appCommands: controller.appCommands)
    private var isEnding = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        // The app's header lies where AppKit would put its tab bar.
        NSWindow.allowsAutomaticWindowTabbing = false
        menuBar.install(in: NSApplication.shared)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try client.start()
        } catch {
            NSAlert(error: error).runModal()
            exit(1)
        }
        let launchPath = StartArguments.folderPath(
            CommandLine.arguments, workingFolder: FileManager.default.currentDirectoryPath)
        Task {
            await controller.start(launchPath: launchPath)
            NSApplication.shared.activate()
        }
    }

    /// The current app ends with its last window too.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Ending the core may take seconds, so it happens off the main thread, and the app ends after it.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Asked again while it ends already.
        guard !isEnding else {
            return .terminateLater
        }
        isEnding = true
        Task { [client, controller] in
            await controller.quit()
            DispatchQueue.global(qos: .userInitiated).async {
                _ = client.shutdown()
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        NSApplication.shared.reply(toApplicationShouldTerminate: true)
                    }
                }
            }
        }
        return .terminateLater
    }
}
