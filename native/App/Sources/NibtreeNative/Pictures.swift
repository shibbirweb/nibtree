import AppKit
import NibtreeKit
import NibtreeScreens

/// `--pictures <scenes> <demos> <out>`: draws every scene of `native/scenes`, light and dark, into PNG files and ends.
/// A scene that cannot be drawn is an error, but the others are still drawn. It runs as the app does, with its core and
/// real windows; the steps act on the stores, never on the mouse or the keyboard.
@MainActor
final class Pictures: NSObject, NSApplicationDelegate {
    /// How long a scene may take to come to rest.
    private static let limit = Duration.seconds(20)
    private static let looks: [(name: String, appearance: NSAppearance.Name)] = [
        ("light", .aqua), ("dark", .darkAqua),
    ]

    private let arguments: PictureArguments
    private let client = CoreClient()
    /// How many folders were asked for, and the last one that opened or could not be.
    private var openings = 0
    private var opened = 0

    private init(_ arguments: PictureArguments) {
        self.arguments = arguments
    }

    /// Nil when the program was not started for pictures.
    static func asked() -> Pictures? {
        do {
            return try PictureArguments(
                CommandLine.arguments, workingFolder: FileManager.default.currentDirectoryPath
            ).map { Pictures($0) }
        } catch {
            say("\(error)")
            exit(2)
        }
    }

    private static func say(_ message: String) {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            var problems = 0
            // Each scene writes its settings, so never where someone has their own.
            let home = FileManager.default.temporaryDirectory
                .appendingPathComponent("nibtree-pictures-\(UUID().uuidString)", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
                setenv("HOME", home.path, 1)
                try client.start()
                problems = try await drawAll()
            } catch {
                Self.say("\(error)")
                problems = 1
            }
            _ = client.shutdown()
            try? FileManager.default.removeItem(at: home)
            exit(problems == 0 ? 0 : 1)
        }
    }

    /// Draws every scene; returns how many pictures failed.
    private func drawAll() async throws -> Int {
        try FileManager.default.createDirectory(atPath: arguments.outFolder, withIntermediateDirectories: true)
        let files = try FileManager.default.contentsOfDirectory(atPath: arguments.scenesFolder)
            .filter { $0.hasSuffix(".json") }.sorted()
        guard !files.isEmpty else {
            throw SceneProblem("No scenes in \(arguments.scenesFolder)")
        }
        var problems = 0
        for file in files {
            for look in Self.looks {
                let name = "\(file.dropLast(".json".count))-\(look.name)"
                do {
                    let json = try Data(contentsOf: URL(fileURLWithPath: "\(arguments.scenesFolder)/\(file)"))
                    let scene = try JSONDecoder().decode(PictureScene.self, from: json)
                    let png = try await draw(scene, named: name, appearance: look.appearance)
                    try png.write(to: URL(fileURLWithPath: "\(arguments.outFolder)/\(name).png"))
                    print("Drew \(name)")
                } catch {
                    problems += 1
                    Self.say("\(name): \(error)")
                }
            }
        }
        return problems
    }

    private func draw(_ scene: PictureScene, named name: String, appearance: NSAppearance.Name) async throws -> Data {
        try await client.saveConfig(configName: .settings, value: .object(scene.settings ?? [:]))
        // Nor does it know the active repository of the scene before it.
        try await client.saveConfig(configName: .state, value: .object(scene.state))
        let window = MainWindow(named: AppInfo.name, client: client, windowLabel: name, isPicture: true)
        defer { window.close() }
        await window.loadSettings(within: Self.limit)
        if let problem = window.settings.problem {
            throw SceneProblem("\(problem.title): \(problem.detail)")
        }
        window.appearance = NSAppearance(named: appearance)
        window.colorSpace = .sRGB
        window.setContentSize(NSSize(width: scene.width, height: scene.height))
        window.orderFrontRegardless()
        let demo = "\(arguments.demosFolder)/\(scene.demo.folderName)"
        if let folder = scene.folder {
            try await open([folder], of: demo, in: window)
        }
        for step in scene.steps {
            switch step {
            case .openFolder(let folder): try await open([folder], of: demo, in: window)
            case .openFolders(let folders): try await open(folders, of: demo, in: window)
            case .activate(let repository): try await window.store.activate(repository)
            case .openMenu(let menu): window.openMenu = menu
            case .openShortcuts: window.isShortcutsOpen = true
            case .selectFile(let file): try window.changes.select(file, in: window.store)
            case .openChangeMenu(let file, let x, let y):
                try window.openChangeMenu(file, at: CGPoint(x: x, y: y))
            case .fold(let fold): try window.changes.fold(fold, in: window.store)
            case .resize(let width, let height): window.setContentSize(NSSize(width: width, height: height))
            case .notify(let note): window.show(note)
            // Not awaited: the question stays open until the window closes.
            case .confirm(let confirm): Task { await window.dialogs.confirm(confirm.question) }
            case .prompt(let prompt): Task { await window.dialogs.prompt(prompt.question) }
            case .pickRepository: Task { await window.pickRepository() }
            case .openWelcomePage(let page): window.welcome.page = page
            case .searchProjects(let text): window.welcome.search(text)
            case .clickFile(let path):
                try await waitForRow(path, in: window)
                try window.files.click(path)
                // The folder is asked for in a task of its own.
                try await Task.sleep(for: .milliseconds(50))
            case .addFile(let path):
                try await waitForRow(path, in: window)
                try window.files.add(path)
            case .openFileMenu(let path, let x, let y):
                try await waitForRow(path, in: window)
                try window.openFileMenu(path, at: CGPoint(x: x, y: y))
            case .chooseItem(let label): try window.chooseItem(label)
            case .openFiles(let files):
                try window.tabs.open(files, in: realPath(of: demo))
                try await SceneWait.untilDone(within: Self.limit) {
                    window.popups.recent.isUpToDate ? nil : "the recent files"
                }
            case .split(let direction): window.tabs.split(window.tabs.shown, direction)
            case .newFile: window.tabs.newUntitled()
            case .editText(let text):
                try await SceneWait.untilDone(within: Self.limit) {
                    window.texts.edit(forScene: text) ? nil : "no editor to change the text of"
                }
            case .showCode(let code):
                try await SceneWait.untilDone(within: Self.limit) {
                    window.show(code) ? nil : "no editor to scroll"
                }
            case .find(let find):
                try await SceneWait.untilDone(within: Self.limit) {
                    window.show(find) ? nil : "no editor to find something in"
                }
            case .openPopup(.navigationBar, let text):
                try await SceneWait.untilDone(within: Self.limit) {
                    window.bar.open(typing: text) ? nil : "the Navigation Bar does not open"
                }
            case .openPopup(let popup, let text):
                try await SceneWait.untilDone(within: Self.limit) {
                    window.popups.open(popup, typing: text) ? nil : "the popup does not open"
                }
            case .typeText(let text):
                try await SceneWait.untilDone(within: Self.limit) {
                    window.dialogs.active == nil ? "no question to type into" : nil
                }
                window.dialogs.typeForScene(text)
            }
        }
        let picture = try await pictureAtRest(of: window, showing: scene.waitFor)
        // Before the next scene empties the files, not after it.
        await window.saveAll()
        return picture
    }

    private func open(_ folders: [String], of demo: String, in window: MainWindow) async throws {
        openings += 1
        let opening = openings
        // Not awaited: a core that never answers must end at the limit too.
        Task {
            await window.store.open(folderPaths: folders.map { $0.isEmpty ? demo : "\(demo)/\($0)" })
            opened = opening
        }
        try await SceneWait.untilDone(within: Self.limit) {
            opened == opening ? nil : window.store.unfinished ?? "opening \(folders)"
        }
        if let problem = window.store.problem {
            throw SceneProblem("\(problem.title): \(problem.detail)")
        }
    }

    /// As the core writes it, without links on the way.
    private func realPath(of folder: String) throws -> String {
        guard let path = realpath(folder, nil) else {
            throw SceneProblem("There is no folder \(folder)")
        }
        defer { free(path) }
        return String(cString: path)
    }

    /// Waits until the folder is read that holds a row of the Files panel.
    private func waitForRow(_ path: String, in window: MainWindow) async throws {
        try await SceneWait.untilDone(within: Self.limit) {
            window.files.isReady(toClick: path) ? nil : "no row \"\(path)\" in the Files panel"
        }
    }

    /// The picture once nothing loads, the text is there and two pictures in a row are the same.
    private func pictureAtRest(of window: MainWindow, showing text: String) async throws -> Data {
        var last: Data?
        try await SceneWait.untilDone(within: Self.limit, every: .milliseconds(300)) {
            if let unfinished = window.unfinished {
                last = nil
                return unfinished
            }
            let shown = window.wordsOverShell + window.files.shownWords + window.tabs.shownWords
            let words = shown + window.changes.shownWords(
                in: window.store, openMenu: window.openMenu, showsShortcuts: window.isShortcutsOpen)
            guard words.contains(where: { $0.contains(text) }) else {
                return "\"\(text)\" is not on the screen"
            }
            let next = try WindowPicture.png(WindowPicture.draw(window))
            defer { last = next }
            return next == last ? nil : "the picture still changes"
        }
        guard let last else {
            throw SceneProblem("No picture")
        }
        return last
    }
}
