/// Which paths of changed files git is given, and the words of the question before a discard (`fileStatus.ts` and
/// `mutations.ts` in `src/lib/views/changes`).
enum ChangePaths {
    /// Of a staged rename the old path too, or half of it stays staged.
    static func unstage(_ files: [FileStatus]) -> [String] {
        var seen: Set<PathKey> = []
        return files.flatMap { [$0.path, $0.origPath].compactMap { $0 } }.filter { seen.insert(PathKey($0)).inserted }
    }

    /// Tracked files get their staged version back; untracked ones are deleted.
    static func discard(_ files: [FileStatus]) -> (tracked: [String], untracked: [String]) {
        (
            files.filter { $0.unstaged != .untracked }.map(\.path),
            files.filter { $0.unstaged == .untracked }.map(\.path)
        )
    }

    /// The files that have something to discard. A submodule has its own commands for that.
    static func discardable(_ files: [FileStatus]) -> [FileStatus] {
        files.filter { !$0.conflicted && $0.unstaged != nil && $0.submodule == nil }
    }

    /// The ones a yes still holds for, by the status after it: still unstaged, and tracked or untracked as they were
    /// when it was asked. A file that was committed or staged meanwhile must not be deleted.
    static func stillDiscardable(_ asked: [FileStatus], now: [FileStatus]) -> [FileStatus] {
        let current = Dictionary(discardable(now).map { (PathKey($0.path), $0) }) { first, _ in first }
        return asked.filter { file in
            current[PathKey(file.path)].map { ($0.unstaged == .untracked) == (file.unstaged == .untracked) } ?? false
        }
    }
}

enum DiscardWords {
    /// `repoName` names the repository when several are open.
    static func question(_ files: [FileStatus], repoName: String?) -> ConfirmQuestion {
        ConfirmQuestion(
            title: files.count == 1 ? "Discard Changes" : "Discard Changes in \(files.count) Files",
            message: message(files, repoName: repoName), confirmLabel: "Discard", isDanger: true)
    }

    private static func message(_ files: [FileStatus], repoName: String?) -> String {
        let untracked = ChangePaths.discard(files).untracked.count
        if files.count == 1 {
            let name = FilePath.split(files[0].path).name
            return untracked == 1
                ? "\(name) is untracked and will be deleted. This cannot be undone."
                : "Unstaged changes to \(name) will be lost. This cannot be undone."
        }
        let place = repoName.map { " in \($0)" } ?? ""
        let deleted = "\(ChangeWords.count(untracked, "untracked file", "untracked files")) will be deleted."
        return [
            "Unstaged changes in \(files.count) files\(place) will be lost.", untracked == 0 ? nil : deleted,
            "This cannot be undone.",
        ]
        .compactMap { $0 }.joined(separator: " ")
    }

    /// What to tell once it is done. `left` files had changed since the question and were not touched.
    static func note(discarded count: Int, left: Int) -> WorkspaceNote {
        let rest = left == 0
            ? nil : "\(ChangeWords.count(left, "file", "files")) changed in git meanwhile and stayed as they are."
        guard count > 0 else {
            return WorkspaceNote(.info, "Nothing was discarded", detail: rest)
        }
        return WorkspaceNote(
            .success, count == 1 ? "Changes discarded" : "Discarded changes in \(count) files", detail: rest)
    }
}
