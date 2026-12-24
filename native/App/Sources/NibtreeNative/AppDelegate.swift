import AppKit
import NibtreeKit
import NibtreeScreens

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindow: MainWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApplication.shared.mainMenu = Self.makeMenu()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let window = MainWindow(named: AppInfo.name)
        mainWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
    }

    /// The current app ends with its last window too.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private static func makeMenu() -> NSMenu {
        let appMenu = NSMenu(title: AppInfo.name)
        appMenu.addItem(
            withTitle: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(
            withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let mainMenu = NSMenu()
        for submenu in [appMenu, windowMenu] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            mainMenu.addItem(item)
        }
        return mainMenu
    }
}
