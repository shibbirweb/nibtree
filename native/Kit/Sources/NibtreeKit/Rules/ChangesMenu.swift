/// A line of a menu of the Changes list.
public enum ChangesMenuLine: Hashable, Sendable {
    case separator
    case item(ChangesMenuItem)
    case ignore(IgnoreMenu)
}

public struct ChangesMenuItem: Hashable, Sendable {
    public enum Action: Hashable, Sendable {
        case stage, unstage, discard
        /// The path of a file in its repository, or of a repository.
        case copyPath
        case activateRepository
        /// It comes with this part of the plan, and is off until then.
        case waiting(part: Int)
    }

    public let label: String
    public let action: Action
    public let isDisabled: Bool
    public let isDanger: Bool

    init(_ label: String, _ action: Action, isDisabled: Bool = false, isDanger: Bool = false) {
        self.label = label
        self.action = action
        self.isDisabled = isDisabled
        self.isDanger = isDanger
    }

    fileprivate static func waiting(_ label: String, _ part: Int) -> ChangesMenuLine {
        .item(ChangesMenuItem(label, .waiting(part: part), isDisabled: true))
    }
}

/// The menus of a right click (`rowMenu` and `headerMenu` in `RepoSection.svelte`).
enum ChangesMenu {
    static func lines(
        for file: FileStatus, in group: ChangeGroup, repoRoot: String, isBusy: Bool
    ) -> [ChangesMenuLine] {
        let copy = [ChangesMenuLine.separator, .item(ChangesMenuItem("Copy Path", .copyPath))]
        guard group != .conflicts else {
            return [
                ChangesMenuItem.waiting("Resolve in Merge Tool", 40),
                ChangesMenuItem.waiting("Show All Conflicts...", 39),
            ] + copy
        }
        var lines: [ChangesMenuLine]
        if group == .staged {
            lines = [.item(ChangesMenuItem("Unstage", .unstage, isDisabled: isBusy))]
        } else {
            lines = [.item(ChangesMenuItem("Stage", .stage, isDisabled: isBusy))]
            if file.submodule == nil {
                lines.append(
                    .item(ChangesMenuItem("Discard Changes...", .discard, isDisabled: isBusy, isDanger: true)))
            }
        }
        if file.submodule != nil {
            let words = ["Open as Repository", "Update Submodule", "Update to Latest Remote"]
            lines += [.separator] + words.map { ChangesMenuItem.waiting($0, 48) }
        }
        if let ignore = IgnoreMenu(repoRoot: repoRoot, path: file.path, isDir: file.path.hasSuffix("/")) {
            lines += [.separator, .ignore(ignore)]
        }
        if file.submodule == nil {
            lines.append(ChangesMenuItem.waiting("Shelve Changes...", 42))
        }
        return lines + copy
    }

    /// The items of the "..." button come before these in part 30.
    static func lines(isActive: Bool, hasConflicts: Bool) -> [ChangesMenuLine] {
        var lines: [ChangesMenuLine] = []
        if hasConflicts {
            lines += [ChangesMenuItem.waiting("Resolve Conflicts...", 39), .separator]
        }
        if !isActive {
            lines.append(.item(ChangesMenuItem("Set as Active Repository", .activateRepository)))
        }
        return lines + [.item(ChangesMenuItem("Copy Repository Path", .copyPath))]
    }
}
