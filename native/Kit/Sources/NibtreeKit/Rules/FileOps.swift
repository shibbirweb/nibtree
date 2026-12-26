/// What the Files panel does with files (`src/lib/views/files/fileOps.ts`): which operations it offers for the selected
/// rows, and the keys that run them while the tree has the keyboard.
public enum FileOp: String, CaseIterable, Sendable {
    case newFile, newFolder, cut, copy, paste, duplicate, rename, trash, copyPaths

    public var label: String {
        switch self {
        case .newFile: "New File..."
        case .newFolder: "New Folder..."
        case .cut: "Cut"
        case .copy: "Copy"
        case .paste: "Paste"
        case .duplicate: "Duplicate"
        case .rename: "Rename..."
        case .trash: "Move to Trash"
        case .copyPaths: "Copy Paths"
        }
    }

    /// The keys that the menu shows beside it, in the notation of `Keybinding`.
    public var keys: String? {
        switch self {
        case .cut: "CmdOrCtrl+X"
        case .copy: "CmdOrCtrl+C"
        case .paste: "CmdOrCtrl+V"
        case .duplicate: "CmdOrCtrl+D"
        case .rename: "F2"
        case .trash: "Cmd+Backspace"
        case .newFile, .newFolder, .copyPaths: nil
        }
    }
}

/// An operation as the menu offers it.
public struct FileOpItem: Hashable, Sendable {
    public let op: FileOp
    public let isDisabled: Bool

    init(_ op: FileOp, isDisabled: Bool = false) {
        self.op = op
        self.isDisabled = isDisabled
    }
}

/// A key pressed in the tree.
public struct FileKey: Hashable, Sendable {
    public enum Name: Hashable, Sendable {
        case f2, f6, backspace, delete, escape
        case letter(String)
    }

    public let name: Name
    public var command = false
    public var control = false
    public var option = false
    public var shift = false

    public init(
        _ name: Name, command: Bool = false, control: Bool = false, option: Bool = false, shift: Bool = false
    ) {
        self.name = name
        self.command = command
        self.control = control
        self.option = option
        self.shift = shift
    }
}

/// What a key in the tree means.
public enum FileKeyOp: Hashable, Sendable {
    case run(FileOp)
    /// Escape drops a cut that was not pasted.
    case clearCut
}

public enum FileOps {
    /// The operations in the menu, in groups with a line between them. One row gets all of them, a workspace folder
    /// only New File, New Folder and Paste. Deleted rows get none.
    public static func groups(for targets: [TreeEntry], canPaste: Bool) -> [[FileOpItem]] {
        guard let first = targets.first, !targets.contains(where: \.deleted) else {
            return []
        }
        let paste = FileOpItem(.paste, isDisabled: !canPaste)
        if targets.count == 1 {
            let create = [FileOpItem(.newFile), FileOpItem(.newFolder)]
            if first.isFolderRoot {
                return [create, [paste]]
            }
            return [
                create, [FileOpItem(.cut), FileOpItem(.copy), paste, FileOpItem(.duplicate)],
                [FileOpItem(.rename), FileOpItem(.trash)],
            ]
        }
        if targets.allSatisfy(\.isFolderRoot) {
            return [[paste]]
        }
        return [[FileOpItem(.cut), FileOpItem(.copy), paste], [FileOpItem(.trash)], [FileOpItem(.copyPaths)]]
    }

    /// The rows that may move, be copied or go to the Trash: workspace folders and deleted rows stay.
    static func movable(_ targets: [TreeEntry]) -> [TreeEntry] {
        targets.filter { !$0.isFolderRoot && !$0.deleted }
    }

    /// The same as paths, without what lies in another one of them.
    static func movablePaths(_ targets: [TreeEntry]) -> [String] {
        TreeSelection.topLevel(movable(targets).map { PathKey($0.path) }).map(\.path)
    }

    /// Where new files and pastes go: into a folder, or next to a file. `fallback` is for no row at all.
    static func targetFolder(_ target: TreeEntry?, fallback: String?) -> String? {
        guard let target else {
            return fallback
        }
        return target.isDir ? target.path : FilePath.parent(of: target.path)
    }

    /// What a key means, or nil. Both Cmd+Backspace and Delete move to the Trash, F2 and Shift+F6 rename.
    public static func keyOp(_ key: FileKey) -> FileKeyOp? {
        let isPlain = !key.command && !key.control && !key.option
        let isCommand = key.command && !key.control && !key.option && !key.shift
        switch key.name {
        case .f2: return isPlain && !key.shift ? .run(.rename) : nil
        case .f6: return isPlain && key.shift ? .run(.rename) : nil
        case .delete: return isPlain && !key.shift ? .run(.trash) : nil
        case .escape: return isPlain && !key.shift ? .clearCut : nil
        case .backspace: return isCommand ? .run(.trash) : nil
        case .letter(let letter):
            guard isCommand else {
                return nil
            }
            switch letter.lowercased() {
            case "x": return .run(.cut)
            case "c": return .run(.copy)
            case "v": return .run(.paste)
            case "d": return .run(.duplicate)
            default: return nil
            }
        }
    }
}
