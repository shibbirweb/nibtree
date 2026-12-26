/// The words of the Changes list, the header and the status bar: `fileStatus.ts`, `sections.ts` and `submoduleModel.ts`
/// of the current app.
public enum ChangeWords {
    /// Nil is a conflict.
    public static func title(_ kind: ChangeKind?) -> String {
        switch kind {
        case nil: "Conflicted"
        case .added: "Added"
        case .modified: "Modified"
        case .deleted: "Deleted"
        case .renamed: "Renamed"
        case .typechange: "Type changed"
        case .untracked: "Untracked"
        case .unknown(let word): word
        }
    }

    /// "new commits, modified content", or nothing for a file that is no submodule.
    public static func submodule(_ change: SubmoduleChange?) -> String {
        guard let change else {
            return ""
        }
        let parts = [
            change.newCommits ? "new commits" : nil, change.modifiedContent ? "modified content" : nil,
            change.untrackedContent ? "untracked content" : nil,
        ]
        return parts.compactMap { $0 }.joined(separator: ", ")
    }

    /// A row's tooltip: what changed, the whole path (both of a rename) and the note.
    public static func rowTitle(_ file: FileStatus, kind: ChangeKind?, note: String) -> String {
        var path = file.path
        if kind == .renamed, let origPath = file.origPath {
            path = "\(origPath) -> \(file.path)"
        }
        return "\(title(kind)): \(path)" + (note.isEmpty ? "" : " (\(note))")
    }

    /// Nil when nothing runs, or when it is something this app does not know.
    public static func operation(_ kind: OpKind?) -> String? {
        switch kind {
        case .merge: "Merging"
        case .rebase: "Rebasing"
        case .cherryPick: "Cherry-picking"
        case .revert: "Reverting"
        case .other: "In progress"
        case nil, .some(.none), .unknown: nil
        }
    }

    // MARK: HEAD, as three places say it

    /// In the Changes list.
    public static func branch(_ head: HeadInfo?) -> String {
        guard let head else {
            return ""
        }
        return head.branch ?? head.shortId.map { "detached at \($0)" } ?? "detached"
    }

    /// In the header.
    public static func headerBranch(_ head: HeadInfo?) -> String {
        head?.branch ?? head?.shortId.map { "HEAD detached at \($0)" } ?? "No branch"
    }

    /// In the status bar; nil shows nothing.
    public static func statusBranch(_ head: HeadInfo?) -> String? {
        head?.branch ?? head?.shortId.map { "detached \($0)" }
    }

    /// "1 change", "2 changes".
    public static func count(_ number: Int, _ one: String, _ many: String) -> String {
        "\(number) \(number == 1 ? one : many)"
    }
}
