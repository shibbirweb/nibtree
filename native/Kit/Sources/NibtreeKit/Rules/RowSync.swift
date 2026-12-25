/// The Sync button of a repository (`src/lib/views/changes/sync.ts`): none without a branch, Publish Branch without an
/// upstream, else Synchronize Changes, shown even when in step, as a click then pulls whatever the remote has.
public enum RowSync: Hashable, Sendable {
    case hidden
    case publish(branch: String)
    case sync(pull: Int, push: Int, upstream: String)

    public init(_ head: HeadInfo?) {
        guard let head, !head.unborn, let branch = head.branch else {
            self = .hidden
            return
        }
        if let upstream = head.upstream {
            self = .sync(pull: head.behind, push: head.ahead, upstream: upstream)
        } else {
            self = .publish(branch: branch)
        }
    }

    /// What a click does.
    public var tooltip: String {
        switch self {
        case .hidden:
            return ""
        case .publish(let branch):
            return "Publish Branch: push \(branch) to the remote and track it"
        case .sync(let pull, let push, let upstream):
            let pulling = "\(ChangeWords.count(pull, "commit", "commits")) from \(upstream)"
            let pushing = "\(ChangeWords.count(push, "commit", "commits")) to \(upstream)"
            switch (pull > 0, push > 0) {
            case (true, true): return "Pull \(pulling), then push \(pushing)"
            case (true, false): return "Pull \(pulling)"
            case (false, true): return "Push \(pushing)"
            case (false, false): return "Sync Changes: pull from \(upstream), then push"
            }
        }
    }

    /// The small count beside the icon, "2↓ 1↑" for example; empty when in step.
    public var badge: String {
        guard case .sync(let pull, let push, _) = self else {
            return ""
        }
        return [pull > 0 ? "\(pull)\u{2193}" : nil, push > 0 ? "\(push)\u{2191}" : nil].compactMap { $0 }
            .joined(separator: " ")
    }
}
