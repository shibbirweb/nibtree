import AppKit
import NibtreeKit
import NibtreeScreens

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let client = CoreClient()
    private lazy var controller = WindowController(client: client)
    private var isEnding = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        // The app's header lies where AppKit would put its tab bar.
        NSWindow.allowsAutomaticWindowTabbing = false
        NSApplication.shared.mainMenu = makeMenu()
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

    @objc private func openNewWindow(_ sender: Any?) {
        controller.openEmptyWindow()
    }

    @objc private func openFolderInNewWindow(_ sender: Any?) {
        controller.chooseFolderForNewWindow()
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

    /// The names and keys of `src/lib/menu/menuSpec.ts`, as far as there is something behind them.
    private func makeMenu() -> NSMenu {
        let appMenu = NSMenu(title: AppInfo.name)
        appMenu.addItem(
            withTitle: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let fileMenu = NSMenu(title: "File")
        let newWindow = fileMenu.addItem(
            withTitle: "New Window", action: #selector(openNewWindow(_:)), keyEquivalent: "n")
        newWindow.keyEquivalentModifierMask = [.command, .shift]
        newWindow.target = self
        fileMenu.addItem(.separator())
        // Without a target, the window in front answers.
        fileMenu.addItem(
            withTitle: "Open Folder...", action: #selector(MainWindow.chooseFolder(_:)), keyEquivalent: "o")
        let openInNewWindow = fileMenu.addItem(
            withTitle: "Open Folder in New Window...", action: #selector(openFolderInNewWindow(_:)),
            keyEquivalent: "")
        openInNewWindow.target = self
        fileMenu.addItem(
            withTitle: "Open Workspace from File...", action: #selector(MainWindow.chooseWorkspaceFile(_:)),
            keyEquivalent: "")
        fileMenu.addItem(.separator())
        fileMenu.addItem(
            withTitle: "Add Folder to Workspace...", action: #selector(MainWindow.chooseFolderToAdd(_:)),
            keyEquivalent: "")
        fileMenu.addItem(
            withTitle: "Save Workspace As...", action: #selector(MainWindow.saveWorkspaceAs(_:)), keyEquivalent: "")
        fileMenu.addItem(.separator())
        fileMenu.addItem(
            withTitle: "Close Folder", action: #selector(MainWindow.closeFolder(_:)), keyEquivalent: "")
        let closeWindow = fileMenu.addItem(
            withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        closeWindow.keyEquivalentModifierMask = [.command, .shift]

        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(
            withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        // AppKit lists the open windows in it by their titles.
        NSApplication.shared.windowsMenu = windowMenu

        let mainMenu = NSMenu()
        for submenu in [appMenu, fileMenu, windowMenu] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            mainMenu.addItem(item)
        }
        return mainMenu
    }
}
