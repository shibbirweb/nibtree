import AppKit
import NibtreeKit
import NibtreeScreens

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let client = CoreClient()
    private var mainWindow: MainWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApplication.shared.mainMenu = Self.makeMenu()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try client.start()
        } catch {
            NSAlert(error: error).runModal()
            exit(1)
        }
        let window = MainWindow(named: AppInfo.name, client: client)
        mainWindow = window
        Task {
            await window.show()
            NSApplication.shared.activate()
        }
        if let folderPath = StartArguments.folderPath(
            CommandLine.arguments, workingFolder: FileManager.default.currentDirectoryPath) {
            window.open(folderPath: folderPath)
        }
    }

    /// The current app ends with its last window too.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Ending the core may take seconds, so it happens off the main thread, and the app ends after it.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { [client, mainWindow] in
            await mainWindow?.saveSettings()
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

    private static func makeMenu() -> NSMenu {
        let appMenu = NSMenu(title: AppInfo.name)
        appMenu.addItem(
            withTitle: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let fileMenu = NSMenu(title: "File")
        // Without a target, the window in front answers.
        fileMenu.addItem(
            withTitle: "Open Folder...", action: #selector(MainWindow.chooseFolder(_:)), keyEquivalent: "o")
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(
            withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let mainMenu = NSMenu()
        for submenu in [appMenu, fileMenu, windowMenu] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            mainMenu.addItem(item)
        }
        return mainMenu
    }
}
