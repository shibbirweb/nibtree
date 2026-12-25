import Foundation


/// What a window shows: folders, or a workspace file and its folders. Neither: the welcome screen.
public struct WindowContent: Codable, Hashable, Sendable {
    public let folderPaths: [String]
    public let workspaceFile: String?

    public static let nothing = WindowContent(folderPaths: [])

    public init(folderPaths: [String], workspaceFile: String? = nil) {
        self.folderPaths = folderPaths
        self.workspaceFile = workspaceFile
    }
}

/// A window to make, as the core's window book has it (src-tauri/src/native/windows.rs).
public struct WindowStart: Codable, Hashable, Sendable {
    public let label: String
    /// Nil lets the window decide: the folder of the command line, else the last session.
    public let open: WindowContent?
    /// Nil for the middle of the screen, and for the usual size.
    public let position: WindowPosition?
    public let size: WindowSize?

    public init(
        label: String, open: WindowContent? = nil, position: WindowPosition? = nil, size: WindowSize? = nil
    ) {
        self.label = label
        self.open = open
        self.position = position
        self.size = size
    }

    /// The first window when there is nothing to bring back.
    public static let usual = WindowStart(label: CoreClient.mainWindow)

    /// What the window opens (`startStep` in `src/lib/windows/windowSession.ts`).
    public func step(launchPath: String?) -> StartStep {
        guard let open else {
            return launchPath.map(StartStep.launch) ?? .session
        }
        if let workspaceFile = open.workspaceFile {
            return .workspaceFile(workspaceFile, folderPaths: open.folderPaths)
        }
        return open.folderPaths.isEmpty ? .welcome : .folders(open.folderPaths)
    }
}

public enum StartStep: Equatable, Sendable {
    case welcome
    case folders([String])
    /// The folders are the ones the file had when it was open last.
    case workspaceFile(String, folderPaths: [String])
    /// The folder of the command line.
    case launch(String)
    /// What `state.json` says was open.
    case session
}

/// The answer to opening a window.
public struct WindowOpened: Codable, Hashable, Sendable {
    public let window: WindowStart
    /// This window is open and shows it already: it only comes to the front.
    public let existing: Bool
}

public enum WindowTitle {
    /// The name of what the window has open, else the app's. macOS lists the windows by it in the Window menu.
    public static func text(workspaceName: String?) -> String {
        let name = workspaceName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? AppInfo.name : name
    }
}
