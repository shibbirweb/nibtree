import Foundation

@testable import NibtreeKit

/// Repositories and statuses made by hand, for tests of the rules.
enum Samples {
    static func repo(_ root: String, relativePath: String = "") -> RepoInfo {
        RepoInfo(
            root: root, name: FilePath.split(root).name, relativePath: relativePath, submodule: false, worktree: false)
    }

    static func file(
        _ path: String, staged: ChangeKind? = nil, unstaged: ChangeKind? = .modified, conflicted: Bool = false,
        origPath: String? = nil
    ) -> FileStatus {
        FileStatus(
            path: path, origPath: origPath, staged: staged, unstaged: unstaged, conflicted: conflicted, submodule: nil)
    }

    static func head(branch: String? = "main", shortId: String? = "abc1234") -> HeadInfo {
        HeadInfo(branch: branch, shortId: shortId, unborn: false, upstream: nil, ahead: 0, behind: 0)
    }

    static func status(_ files: [FileStatus], operation: OpKind = .none) -> RepoStatus {
        RepoStatus(
            head: head(), op: OpState(kind: operation, description: "", oursLabel: "", theirsLabel: ""), bisect: nil,
            files: files)
    }

    static func json(_ value: some Encodable) throws -> String {
        String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }
}
