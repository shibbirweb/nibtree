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
    private var isAsking = false
    /// Someone agreed that texts which are not saved go.
    private var mayLoseTexts = false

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

    /// Texts that are not saved are kept first, also when macOS ends the app at log out. A question cannot be answered
    /// while the app is ending, so then it does not end yet: it asks, and ends after a yes.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Asked again while it ends already.
        guard !isEnding else {
            return .terminateLater
        }
        if !mayLoseTexts, controller.asksBeforeQuitting {
            askToQuit()
            return .terminateCancel
        }
        isEnding = true
        Task { [controller] in
            if !mayLoseTexts, !(await controller.keepTexts()) {
                isEnding = false
                NSApplication.shared.reply(toApplicationShouldTerminate: false)
                askToQuit()
                return
            }
            await controller.quit()
            endCore()
        }
        return .terminateLater
    }

    /// Asks in each window that would lose something, and ends the app after a yes in all of them.
    private func askToQuit() {
        guard !isAsking else {
            return
        }
        isAsking = true
        Task { [controller] in
            mayLoseTexts = await controller.mayQuit()
            isAsking = false
            if mayLoseTexts {
                NSApplication.shared.terminate(nil)
            }
        }
    }

    /// Ending the core may take seconds, so it happens off the main thread, and the app ends after it.
    private func endCore() {
        DispatchQueue.global(qos: .userInitiated).async { [client] in
            _ = client.shutdown()
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    NSApplication.shared.reply(toApplicationShouldTerminate: true)
                }
            }
        }
    }
}
