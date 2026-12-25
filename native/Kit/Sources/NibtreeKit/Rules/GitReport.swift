/// What a git operation is told as (`src/lib/notifications/gitReport.ts`): a title that names the branch and where it
/// went, and a short detail read from git's own output, so that a list of pushes and pulls tells each one apart. When
/// there was nothing to do it is told as news, not as work done.
public enum GitReport {
    /// Fetch: which remote, and what it brought.
    public static func fetch(
        _ output: String, head: HeadInfo?, allRemotes: Bool, prune: Bool = false
    ) -> WorkspaceNote {
        let place = allRemotes ? "all remotes" : upstreamRemote(head) ?? "the remote"
        let detail = GitOutputText.summary(output)
        if GitOutputText.refUpdates(output).allSatisfy({ $0.flag == "=" }) {
            return WorkspaceNote(.info, "Fetched \(place): nothing new", detail: detail)
        }
        return WorkspaceNote(.success, "Fetched \(place)\(prune ? " and pruned" : "")", detail: detail)
    }

    /// Pull: from which upstream into which branch, or that it was up to date already.
    public static func pull(_ output: String, head: HeadInfo?, rebase: Bool = false) -> WorkspaceNote {
        let branch = name(of: head)
        let detail = GitOutputText.summary(output)
        if GitOutputText.isUpToDate(output) {
            let title = "\(branch) is up to date" + (head?.upstream.map { " with \($0)" } ?? "")
            return WorkspaceNote(.info, title, detail: detail)
        }
        let from = head?.upstream.map { "\($0) into \(branch)" } ?? "into \(branch)"
        return WorkspaceNote(.success, "Pulled \(from)\(rebase ? " with rebase" : "")", detail: detail)
    }

    /// Push: how many commits of which branch went where; a first push names the new upstream.
    public static func push(_ output: String, head: HeadInfo?, force: Bool = false) -> WorkspaceNote {
        let branch = name(of: head)
        let upstream = head?.upstream ?? GitOutputText.trackedUpstream(output)
        let detail = GitOutputText.summary(output)
        if GitOutputText.isUpToDate(output) {
            let title = "\(branch) is up to date" + (upstream.map { " on \($0)" } ?? "")
            return WorkspaceNote(.info, title, detail: detail)
        }
        let target = upstream.map { " to \($0)" } ?? ""
        if force {
            return WorkspaceNote(.success, "Force pushed \(branch)\(target)", detail: detail)
        }
        let ahead = head?.upstream == nil ? 0 : head?.ahead ?? 0
        let what = ahead > 0 ? "\(commits(ahead)) of \(branch)" : branch
        return WorkspaceNote(.success, "Pushed \(what)\(target)", detail: detail)
    }

    /// Publish: the new branch and the upstream git set up for it.
    public static func publishTitle(_ branchName: String, _ output: String) -> String {
        "Published \(branchName)" + (GitOutputText.trackedUpstream(output).map { " to \($0)" } ?? "")
    }

    /// Commit: on which branch, and the new commit's id and subject with the files it changed.
    public static func commit(
        standardOutput: String, errorOutput: String, branchName: String?, amend: Bool
    ) -> WorkspaceNote {
        let title = (amend ? "Amended the last commit" : "Committed") + (branchName.map { " on \($0)" } ?? "")
        return WorkspaceNote(.success, title, detail: GitOutputText.summary("\(standardOutput)\n\(errorOutput)"))
    }

    /// Push tags: which remote, and the tags it did not have.
    public static func pushTags(_ output: String, head: HeadInfo?) -> WorkspaceNote {
        let remote = upstreamRemote(head) ?? "the remote"
        if GitOutputText.isUpToDate(output) {
            return WorkspaceNote(.info, "\(remote) has every tag already")
        }
        return WorkspaceNote(.success, "Pushed tags to \(remote)", detail: GitOutputText.summary(output))
    }

    /// Sync: the branch and its upstream, with how many commits went each way.
    public static func sync(head: HeadInfo?, pulled: Int, pushed: Int) -> WorkspaceNote {
        let branch = name(of: head)
        let upstream = head?.upstream.map { " with \($0)" } ?? ""
        let detail =
            switch (pulled > 0, pushed > 0) {
            case (true, true): "Pulled \(commits(pulled)), pushed \(commits(pushed))"
            case (true, false): "Pulled \(commits(pulled))"
            case (false, true): "Pushed \(commits(pushed))"
            case (false, false): ""
            }
        if detail.isEmpty {
            return WorkspaceNote(.info, "\(branch) is in sync\(upstream)")
        }
        return WorkspaceNote(.success, "Synced \(branch)\(upstream)", detail: detail)
    }

    /// How an operation that was stopped ended.
    public enum Ending: String, Sendable {
        case finished = "Finished"
        case aborted = "Aborted"
    }

    /// Continue or Abort: which operation on which branch, with git's own description of it.
    public static func operation(_ ending: Ending, _ operation: OpState?, head: HeadInfo?) -> WorkspaceNote {
        let name =
            switch operation?.kind {
            case .merge: "merge"
            case .rebase: "rebase"
            case .cherryPick: "cherry-pick"
            case .revert: "revert"
            case nil, .some(.none), .other, .unknown: "operation"
            }
        let place = head?.branch.map { " on \($0)" } ?? ""
        let description = operation?.description ?? ""
        return WorkspaceNote(
            .success, "\(ending.rawValue) the \(name)\(place)", detail: description.isEmpty ? nil : description)
    }

    /// The remote a branch's upstream lives on: origin for origin/main.
    public static func upstreamRemote(_ head: HeadInfo?) -> String? {
        guard let upstream = head?.upstream, let slash = upstream.firstIndex(of: "/") else {
            return nil
        }
        return String(upstream[..<slash])
    }

    private static func commits(_ count: Int) -> String {
        ChangeWords.count(count, "commit", "commits")
    }

    private static func name(of head: HeadInfo?) -> String {
        head?.branch ?? "HEAD"
    }
}
