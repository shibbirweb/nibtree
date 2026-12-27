import AppKit
import NibtreeKit

/// All windows by their label in the core: makes the ones of the last session at the start, opens new ones, brings one
/// to the front instead of opening a folder twice, and tells the core what happens to each
/// (`src-tauri/src/commands/window/desktop.rs`).
@MainActor
public final class WindowController: NSObject, NSWindowDelegate {
    /// How long the core may take before the app goes on without its answer.
    private static let startLimit = Duration.seconds(1)
    private static let quitLimit = Duration.seconds(2)

    /// In the order they were made.
    public private(set) var windows: [MainWindow] = []
    private let client: CoreClient
    /// One for all windows, also after the first one closed.
    let server: McpServer
    private let shareLook: @MainActor (Preferences) -> Void
    private var restored: [WindowStart]?
    /// Windows that closed, until their settings are written and the core knows.
    private var leaving: [String: Task<Void, Never>] = [:]
    /// Windows that ask or write before they close.
    private var asking: Set<String> = []
    private var isQuitting = false

    public init(
        client: CoreClient, shareLook: @escaping @MainActor (Preferences) -> Void = SharedLook.use
    ) {
        self.client = client
        server = McpServer(client: client, tools: MainWindow.toolList)
        self.shareLook = shareLook
    }

    public func window(labeled windowLabel: String) -> MainWindow? {
        windows.first { $0.windowLabel == windowLabel }
    }

    // MARK: Opening

    /// Makes the windows of the last session, or one with the folder of the command line, and returns once they show.
    public func start(launchPath: String?) async {
        let asking = Task { [client] in
            let screens = NSScreen.screens.map { Self.place(of: $0) }
            restored = try? await client.restoreWindows(screens: screens, launchFolder: launchPath != nil)
        }
        await TimeLimit.wait(Self.startLimit, for: asking)
        var starts = restored ?? []
        if starts.isEmpty {
            starts = [.usual]
        }
        await show(starts, launchPath: launchPath)
    }

    private static func place(of screen: NSScreen) -> WindowBounds {
        let firstScreen = NSScreen.screens.first ?? screen
        return WindowPlaces.inBook(
            frame: WindowBounds(screen.frame), firstScreenHeight: Double(firstScreen.frame.height))
    }

    /// Makes windows and shows them in this order, the last one in front, each once it has its settings.
    private func show(_ starts: [WindowStart], launchPath: String? = nil) async {
        let made = starts.map { (start: $0, window: make($0)) }
        for (start, window) in made {
            // Not awaited: a window shows while its folder is still read.
            Task {
                await window.begin(start, launchPath: launchPath)
            }
        }
        let ready = made.map { item in
            Task { await item.window.loadSettings(within: Self.startLimit) }
        }
        for (item, reading) in zip(made, ready) {
            await reading.value
            // Someone may have quit meanwhile.
            if !isQuitting {
                Presence.show(item.window)
            }
        }
    }

    private func make(_ start: WindowStart) -> MainWindow {
        let window = MainWindow(
            named: AppInfo.name, client: client, windowLabel: start.label, shareLook: shareLook)
        window.settingsApplied = { [server] in server.use($0) }
        window.place(at: start)
        window.opener.focus = { [weak self] in self?.focus($0) ?? false }
        window.openNewWindow = { [weak self, weak window] in self?.openEmptyWindow(from: window) }
        window.openFolderInNewWindow = { [weak self, weak window] in self?.chooseFolderForNewWindow(from: window) }
        window.openContentInNewWindow = { [weak self, weak window] content in
            guard let self, let window else {
                return
            }
            Task {
                await self.open(content, from: window)
            }
        }
        // The files on disk are the same for all windows, so none is written that another one has unsaved.
        window.popups.replace.unsavedPaths = { [weak self, weak window] in
            (self?.windows ?? [window].compactMap { $0 }).flatMap(\.texts.unsavedPaths)
        }
        window.isFirstWindow = { [weak self, weak window] in self?.windows.first === window }
        window.delegate = self
        windows.append(window)
        tellPlace(of: window)
        return window
    }

    /// File > New Window (nothing in it) and Open Folder in New Window. A folder that a window shows already only
    /// brings that one to the front.
    public func open(_ content: WindowContent, from window: MainWindow) async {
        guard !isQuitting, let opened = await window.opener.openWindow(content), !isQuitting else {
            return
        }
        if !opened.existing {
            await show([opened.window])
        } else if !focus(opened.window.label) {
            // A window of the last session that this start never made, as the core answered too late: it is made now.
            await show([WindowStart(label: opened.window.label, open: content)])
        }
    }

    /// Brings a window to the front, also out of the Dock. False when there is no such window.
    @discardableResult
    public func focus(_ windowLabel: String) -> Bool {
        guard let window = window(labeled: windowLabel) else {
            return false
        }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        Presence.show(window)
        return true
    }

    // MARK: The menu

    /// The window the menu bar is about: the one in front, also under a dialog of macOS. Nil when all are in the Dock.
    public var frontWindow: MainWindow? {
        let application = NSApplication.shared
        let key = application.keyWindow
        return key as? MainWindow ?? key?.sheetParent as? MainWindow ?? application.mainWindow as? MainWindow
    }

    /// Where a new window is asked for; one in the Dock when there is no other.
    private var current: MainWindow? { frontWindow ?? windows.last }

    /// What works without a window in front.
    public var appCommands: [CommandId: @MainActor () -> Void] {
        var commands: [CommandId: @MainActor () -> Void] = [:]
        for (command, link) in HelpLink.commands {
            commands[command] = { link.open() }
        }
        commands[.fileNewWindow] = { [weak self] in self?.openEmptyWindow() }
        commands[.fileOpenFolderNewWindow] = { [weak self] in self?.chooseFolderForNewWindow() }
        return commands
    }

    /// File > New Window, also from the menu in a window's header.
    public func openEmptyWindow(from asking: MainWindow? = nil) {
        guard let window = asking ?? current else {
            return
        }
        Task {
            await open(.nothing, from: window)
        }
    }

    /// File > Open Folder in New Window...
    public func chooseFolderForNewWindow(from asking: MainWindow? = nil) {
        guard let window = asking ?? current else {
            return
        }
        window.askForFolder("Open Folder in New Window") { [weak self, weak window] folderPath in
            guard let self, let window else {
                return
            }
            Task {
                await self.open(WindowContent(folderPaths: [folderPath]), from: window)
            }
        }
    }

    // MARK: Closing

    /// A window with texts that are not saved closes once they are kept, or once someone agreed to lose them.
    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard let window = sender as? MainWindow, window.texts.mustFinish else {
            return true
        }
        if asking.insert(window.windowLabel).inserted {
            Task {
                let mayGo = await window.texts.mayLeave("Close the window")
                asking.remove(window.windowLabel)
                if mayGo {
                    window.close()
                }
            }
        }
        return false
    }

    /// Ending the app has to ask first, as a window would lose texts.
    public var asksBeforeQuitting: Bool { windows.contains { $0.texts.asksBeforeLeaving } }

    /// Every window keeps its texts, or asks when it cannot: false when one of them stays.
    public func mayQuit() async -> Bool {
        for window in windows where window.texts.mustFinish {
            if window.texts.asksBeforeLeaving {
                focus(window.windowLabel)
            }
            if !(await window.texts.mayLeave("Close the window")) {
                return false
            }
        }
        return true
    }

    /// Every window keeps its texts, without a question: false when one of them cannot.
    public func keepTexts() async -> Bool {
        var areKept = true
        for window in windows {
            areKept = await window.texts.keepAll() && areKept
        }
        return areKept
    }

    public func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? MainWindow, let index = windows.firstIndex(of: window) else {
            return
        }
        windows.remove(at: index)
        let windowLabel = window.windowLabel
        leaving[windowLabel] = Task { [client] in
            try? await client.windowClosed(windowLabel)
            await window.saveSettings()
            leaving[windowLabel] = nil
        }
    }

    /// Returns when the core let go of every window that closed. In the app no label comes back, but tests start a
    /// controller after another on one core.
    func finishLeaving() async {
        for task in Array(leaving.values) {
            await task.value
        }
    }

    /// The app ends: every window writes its settings, then the core keeps the windows that are open for the next
    /// start. Returns in time even when the core does not answer.
    public func quit() async {
        guard !isQuitting else {
            return
        }
        isQuitting = true
        let saving = windows.map { window in
            Task { await window.saveAll() }
        }
        let last = Array(leaving.values) + saving
        await TimeLimit.wait(Self.quitLimit, for: Task {
            for task in last {
                await task.value
            }
        })
        await TimeLimit.wait(Self.quitLimit, for: Task { [client] in
            try? await client.windowsQuit()
        })
    }

    // MARK: What the core hears

    public func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? MainWindow else {
            return
        }
        let windowLabel = window.windowLabel
        Task { [client] in
            try? await client.windowFocused(windowLabel)
        }
    }

    public func windowDidMove(_ notification: Notification) {
        if let window = notification.object as? MainWindow {
            tellPlace(of: window)
        }
    }

    public func windowDidResize(_ notification: Notification) {
        if let window = notification.object as? MainWindow {
            tellPlace(of: window)
        }
    }

    private func tellPlace(of window: MainWindow) {
        let (place, windowLabel) = (window.placeInBook, window.windowLabel)
        Task { [client] in
            // Only the next start would miss it.
            try? await client.windowMoved(to: place, window: windowLabel)
        }
    }
}
