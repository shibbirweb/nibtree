/// One screen that CI draws with the native app and with the current one (`native/scenes/<name>.json`). The current
/// app's side reads the same file in `native/scripts/pictures/scenes.ts`: a word added here is added there too.
public struct PictureScene: Decodable, Equatable, Sendable {
    /// Which demo folder of `native/scripts/make-demos.sh`.
    public enum Demo: String, Decodable, Sendable {
        case clean
        case messy

        /// The folder's name.
        public var folderName: String { "\(rawValue) demo" }
    }

    /// What a step folds or opens.
    public enum Fold: Equatable, Sendable {
        /// The list of repositories without changes.
        case cleanRepositories
        /// A repository, by its path in the open folder.
        case repository(String)
        case group(ChangeGroup, repository: String)
    }

    /// What is done before the picture. A step acts on the app's state; none sends a click or a key to the system.
    public enum Step: Equatable, Sendable {
        /// Opens another folder of the demo, by its path in it.
        case openFolder(String)
        /// Opens several folders of the demo as one workspace.
        case openFolders([String])
        /// Makes a repository the active one, by its path in its workspace folder.
        case activate(String)
        case openMenu(HeaderMenu)
        /// Help > Keyboard Shortcuts.
        case openShortcuts
        case selectFile(FileSelection)
        /// A right click on such a row, with the menu at a point of the window.
        case openChangeMenu(FileSelection, x: Int, y: Int)
        case fold(Fold)
        case resize(width: Int, height: Int)
        /// A message, as a toast that stays or in the Notifications panel.
        case notify(SceneNote)
        case confirm(SceneConfirm)
        case prompt(ScenePrompt)
        /// The status bar's list of repositories.
        case pickRepository
        /// A page of the welcome screen.
        case openWelcomePage(WelcomePage)
        /// A text in the welcome screen's search field.
        case searchProjects(String)
        /// A click on a row of the Files panel, by its path in the demo.
        case clickFile(String)
        /// The same with Cmd: one more row is selected.
        case addFile(String)
        /// A right click on such a row, with the menu at a point of the window. It stays open.
        case openFileMenu(String, x: Int, y: Int)
        /// An item of the menu that a right click opened, by its words.
        case chooseItem(String)
        /// A text in the question that is open, in place of what it holds.
        case typeText(String)
        case openFiles(SceneFiles)
        /// Split Right or Split Down with the tab that shows; the new group is the focused one then.
        case split(GroupLayout.Direction)
        /// File > New File.
        case newFile
        /// Another text in the editor that shows, which is not saved.
        case editText(String)
        /// Folds lines of the editor that shows and scrolls it.
        case showCode(SceneCode)
        /// Opens the find bar of that editor and looks for a text.
        case find(SceneFind)
        /// Opens a popup that searches and types a text.
        case openPopup(ScenePopup, String)
    }

    public let demo: Demo
    /// The folder that is opened, by its path in the demo; empty for the demo itself. Left out, nothing opens: the
    /// welcome screen.
    public let folder: String?
    /// The window's content in points.
    public let width: Int
    public let height: Int
    public let steps: [Step]
    /// What `settings.json` holds, in both apps.
    public let settings: [String: JSONValue]?
    /// What `state.json` holds for this scene besides `state`'s own.
    public let layout: [String: JSONValue]?
    /// A text that must be on the screen, so that a picture of the wrong thing is an error.
    public let waitFor: String
    /// What the current app shows here and this one does not yet, for the report.
    public let missing: [String]

    /// What `state.json` holds, in both apps: the bars and the Changes panel show, the right side is closed.
    public var state: [String: JSONValue] {
        ["explorerOpen": .bool(false)].merging(layout ?? [:]) { $1 }
    }
}

extension PictureScene.Step: Decodable {
    private enum Key: String, CodingKey {
        case action = "do"
        case folder, folders, menu, repository, path, area, group, width, height, page, text, x, y, label, direction
        case popup
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        let action = try values.decode(String.self, forKey: .action)
        switch action {
        case "openFolder":
            self = .openFolder(try values.decode(String.self, forKey: .folder))
        case "openFolders":
            self = .openFolders(try values.decode([String].self, forKey: .folders))
        case "activate":
            self = .activate(try values.decode(String.self, forKey: .repository))
        case "openMenu":
            self = .openMenu(try values.decode(HeaderMenu.self, forKey: .menu))
        case "openShortcuts":
            self = .openShortcuts
        case "selectFile":
            self = .selectFile(try Self.change(values))
        case "openChangeMenu":
            self = .openChangeMenu(
                try Self.change(values), x: try values.decode(Int.self, forKey: .x),
                y: try values.decode(Int.self, forKey: .y))
        case "fold":
            self = .fold(try Self.fold(values))
        case "resize":
            self = .resize(
                width: try values.decode(Int.self, forKey: .width),
                height: try values.decode(Int.self, forKey: .height))
        case "notify":
            self = .notify(try SceneNote(from: decoder))
        case "confirm":
            self = .confirm(try SceneConfirm(from: decoder))
        case "prompt":
            self = .prompt(try ScenePrompt(from: decoder))
        case "pickRepository":
            self = .pickRepository
        case "openWelcomePage":
            self = .openWelcomePage(try values.decode(WelcomePage.self, forKey: .page))
        case "searchProjects":
            self = .searchProjects(try values.decode(String.self, forKey: .text))
        case "clickFile":
            self = .clickFile(try values.decode(String.self, forKey: .path))
        case "addFile":
            self = .addFile(try values.decode(String.self, forKey: .path))
        case "openFileMenu":
            self = .openFileMenu(
                try values.decode(String.self, forKey: .path), x: try values.decode(Int.self, forKey: .x),
                y: try values.decode(Int.self, forKey: .y))
        case "chooseItem":
            self = .chooseItem(try values.decode(String.self, forKey: .label))
        case "openFiles":
            self = .openFiles(try SceneFiles(from: decoder))
        case "split":
            self = .split(try values.decode(GroupLayout.Direction.self, forKey: .direction))
        case "newFile":
            self = .newFile
        case "editText":
            // A long text is given as its lines.
            let lines = try? values.decode([String].self, forKey: .text)
            self = .editText(try lines?.joined(separator: "\n") ?? values.decode(String.self, forKey: .text))
        case "showCode":
            self = .showCode(try SceneCode(from: decoder))
        case "find":
            self = .find(try SceneFind(from: decoder))
        case "openPopup":
            self = .openPopup(
                try values.decode(ScenePopup.self, forKey: .popup),
                try values.decodeIfPresent(String.self, forKey: .text) ?? "")
        case "typeText":
            self = .typeText(try values.decode(String.self, forKey: .text))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .action, in: values, debugDescription: "There is no step \"\(action)\"")
        }
    }

    private static func change(_ values: KeyedDecodingContainer<Key>) throws -> FileSelection {
        FileSelection(
            repoRoot: try values.decode(String.self, forKey: .repository),
            path: try values.decode(String.self, forKey: .path),
            area: try values.decode(ChangeArea.self, forKey: .area))
    }

    private static func fold(_ values: KeyedDecodingContainer<Key>) throws -> PictureScene.Fold {
        guard let word = try values.decodeIfPresent(String.self, forKey: .group) else {
            return .repository(try values.decode(String.self, forKey: .repository))
        }
        if word == "clean" {
            return .cleanRepositories
        }
        guard let group = ChangeGroup(rawValue: word) else {
            throw DecodingError.dataCorruptedError(
                forKey: .group, in: values, debugDescription: "There is no group \"\(word)\"")
        }
        return .group(group, repository: try values.decode(String.self, forKey: .repository))
    }
}

/// Why a scene has no picture.
public struct SceneProblem: Error, Equatable, CustomStringConvertible, Sendable {
    public let description: String

    public init(_ description: String) {
        self.description = description
    }
}

/// `--pictures <scenes> <demos> <out>`: draw every scene and end.
public struct PictureArguments: Equatable, Sendable {
    public let scenesFolder: String
    public let demosFolder: String
    public let outFolder: String

    /// Nil when the program was not started for pictures. `arguments` begins with the program's own path.
    public init?(_ arguments: [String], workingFolder: String) throws {
        guard let index = arguments.firstIndex(of: "--pictures") else {
            return nil
        }
        let folders = arguments[(index + 1)...].map { FilePath.absolute($0, in: workingFolder) }
        guard folders.count == 3 else {
            throw SceneProblem("--pictures needs three folders: the scenes, the demos and where the pictures go")
        }
        scenesFolder = folders[0]
        demosFolder = folders[1]
        outFolder = folders[2]
    }
}
