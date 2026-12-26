import Testing

@testable import NibtreeKit

/// The cases of `src/lib/notifications/gitReport.test.ts`.
@Suite("Git report")
struct GitReportTests {
    // Output recorded from git 2.4x with --progress (the app drops progress lines ending in a carriage return).
    private let fetch = """
        remote: Total 9 (delta 0), reused 0 (delta 0), pack-reused 0 (from 0)
        From github.com:acme/storefront
           7eba1a2..fc63817  main       -> origin/main
         * [new branch]      feature    -> origin/feature
         * [new tag]         v1         -> v1
         - [deleted]         (none)     -> origin/old
         + 1111111...2222222 wip        -> origin/wip  (forced update)
        """
    private let pullFastForward = """
        From github.com:acme/storefront
           7eba1a2..fc63817  main       -> origin/main
        Updating 7eba1a2..fc63817
        Fast-forward
         f | 1 +
         1 file changed, 1 insertion(+)
        """
    private let pullMerge = """
           fc63817..510aba1  main       -> origin/main
        Merge made by the 'ort' strategy.
         2 files changed, 3 insertions(+), 1 deletion(-)
        """
    private let pullRebase =
        "   510aba1..3d26132  main -> origin/main\rRebasing (1/2)\r"
        + "Successfully rebased and updated refs/heads/main."
    private let push = """
        To github.com:acme/storefront.git
           0867b60..7eba1a2  main -> main
        """
    private let firstPush = """
        To github.com:acme/storefront.git
         * [new branch]      feature -> feature
        branch 'feature' set up to track 'origin/feature'.
        """
    private let rejected = " ! [rejected]        main -> main (fetch first)"

    private func head(
        branch: String = "main", upstream: String? = "origin/main", ahead: Int = 2
    ) -> HeadInfo {
        HeadInfo(branch: branch, shortId: "7eba1a2", unborn: false, upstream: upstream, ahead: ahead, behind: 0)
    }

    // MARK: Reading git's output

    @Test("reads every kind of ref line")
    func refLines() {
        let updates = GitOutputText.refUpdates(fetch)
        let read = updates.map { [$0.flag, $0.summary, $0.to] }
        #expect(read == [
            [" ", "7eba1a2..fc63817", "origin/main"],
            ["*", "[new branch]", "origin/feature"],
            ["*", "[new tag]", "v1"],
            ["-", "[deleted]", "origin/old"],
            ["+", "1111111...2222222", "origin/wip"],
        ])
        let refused = GitOutputText.refUpdates(rejected)
        #expect(refused == [
            RefUpdate(flag: "!", summary: "[rejected]", from: "main", to: "main", reason: "fetch first"),
        ])
    }

    @Test("keeps one fact per line and drops the progress")
    func facts() {
        let fetched = [
            "origin/main: 7eba1a2..fc63817", "New branch origin/feature", "New tag v1", "Deleted origin/old",
            "origin/wip: 1111111...2222222 (forced)",
        ]
        #expect(GitOutputText.summary(fetch) == fetched.joined(separator: "\n"))
        let pulled = ["origin/main: 7eba1a2..fc63817", "Fast-forward", "1 file changed, 1 insertion(+)"]
        #expect(GitOutputText.summary(pullFastForward) == pulled.joined(separator: "\n"))
        #expect(GitOutputText.summary(pullMerge)?.contains("Made a merge commit\n2 files changed") == true)
        #expect(GitOutputText.summary(pullRebase) == "origin/main: 510aba1..3d26132\nRebased")
        #expect(GitOutputText.summary(firstPush) == "New branch feature\nTracks origin/feature")
        let committed = "[main 74dae5f] Fix the cart total\n 1 file changed, 2 insertions(+)"
        #expect(
            GitOutputText.summary(committed) == "74dae5f Fix the cart total\n1 file changed, 2 insertions(+)")
        #expect(GitOutputText.summary("Everything up-to-date") == nil)
        #expect(GitOutputText.summary("") == nil)
    }

    @Test("reads lines that end as on Windows, and says why a ref was refused")
    func otherLines() {
        let output = "Updating 7eba1a2..fc63817\r\nFast-forward\r\n"
        #expect(GitOutputText.summary(output) == "7eba1a2..fc63817\nFast-forward")
        #expect(GitOutputText.summary(rejected) == "Rejected main (fetch first)")
        #expect(GitOutputText.summary("[main (root-commit) 74dae5f] é") == "74dae5f é")
        #expect(GitOutputText.isUpToDate("From x\nAlready up to date.\n"))
    }

    @Test("lists a few refs, then how many more")
    func manyRefs() {
        let lines = (0..<GitOutputText.mostRefLines + 3).map { " * [new branch]      b\($0) -> origin/b\($0)" }
        let summary = GitOutputText.summary(lines.joined(separator: "\n")) ?? ""
        let facts = summary.split(separator: "\n")
        #expect(facts.count == GitOutputText.mostRefLines + 1)
        #expect(facts.last == "and 3 more")
    }

    @Test("finds the upstream's remote")
    func remote() {
        #expect(GitReport.upstreamRemote(head()) == "origin")
        #expect(GitReport.upstreamRemote(head(upstream: nil)) == nil)
        #expect(GitReport.upstreamRemote(nil) == nil)
    }

    // MARK: Titles

    @Test("names the remote a fetch read, or says it brought nothing")
    func fetches() {
        let one = GitReport.fetch(fetch, head: head(), allRemotes: false)
        #expect(one.title == "Fetched origin")
        #expect(one.kind == .success)
        let all = GitReport.fetch(fetch, head: head(), allRemotes: true, prune: true)
        #expect(all.title == "Fetched all remotes and pruned")
        let nothing = GitReport.fetch("", head: head(), allRemotes: false)
        #expect(nothing == WorkspaceNote(.info, "Fetched origin: nothing new"))
    }

    @Test("names the upstream and branch of a pull")
    func pulls() {
        #expect(GitReport.pull(pullFastForward, head: head()).title == "Pulled origin/main into main")
        let rebased = GitReport.pull(pullRebase, head: head(), rebase: true)
        #expect(rebased.title == "Pulled origin/main into main with rebase")
        let current = GitReport.pull("Already up to date.", head: head())
        #expect(current == WorkspaceNote(.info, "main is up to date with origin/main"))
        #expect(GitReport.pull(pullMerge, head: head(upstream: nil)).title == "Pulled into main")
    }

    @Test("counts the commits a push sent and where")
    func pushes() {
        let two = WorkspaceNote(
            .success, "Pushed 2 commits of main to origin/main", detail: "main: 0867b60..7eba1a2")
        #expect(GitReport.push(push, head: head()) == two)
        #expect(GitReport.push(push, head: head(ahead: 1)).title == "Pushed 1 commit of main to origin/main")
        #expect(GitReport.push(push, head: head(), force: true).title == "Force pushed main to origin/main")
        let current = GitReport.push("Everything up-to-date", head: head())
        #expect(current == WorkspaceNote(.info, "main is up to date on origin/main"))
        let first = GitReport.push(firstPush, head: head(branch: "feature", upstream: nil, ahead: 0))
        #expect(first.title == "Pushed feature to origin/feature")
        #expect(GitReport.publishTitle("feature", firstPush) == "Published feature to origin/feature")
        #expect(GitReport.publishTitle("feature", "") == "Published feature")
    }

    @Test("names the remote tags went to")
    func tags() {
        let pushed = GitReport.pushTags(" * [new tag]         v2 -> v2", head: head())
        #expect(pushed == WorkspaceNote(.success, "Pushed tags to origin", detail: "New tag v2"))
        #expect(GitReport.pushTags("Everything up-to-date", head: head()).kind == .info)
    }

    @Test("says how many commits a sync moved each way")
    func syncs() {
        let both = WorkspaceNote(
            .success, "Synced main with origin/main", detail: "Pulled 3 commits, pushed 1 commit")
        #expect(GitReport.sync(head: head(), pulled: 3, pushed: 1) == both)
        #expect(GitReport.sync(head: head(), pulled: 0, pushed: 2).detail == "Pushed 2 commits")
        #expect(GitReport.sync(head: head(), pulled: 1, pushed: 0).detail == "Pulled 1 commit")
        let none = GitReport.sync(head: head(), pulled: 0, pushed: 0)
        #expect(none == WorkspaceNote(.info, "main is in sync with origin/main"))
    }

    @Test("names the branch of a commit and shows the new commit")
    func commits() {
        let output = "[main 74dae5f] Fix the cart total\n 1 file changed, 2 insertions(+)"
        let made = GitReport.commit(standardOutput: output, errorOutput: "", branchName: "main", amend: false)
        let detail = "74dae5f Fix the cart total\n1 file changed, 2 insertions(+)"
        #expect(made == WorkspaceNote(.success, "Committed on main", detail: detail))
        let amended = GitReport.commit(standardOutput: output, errorOutput: "", branchName: nil, amend: true)
        #expect(amended.title == "Amended the last commit")
    }

    @Test("names the operation and branch of Continue and Abort")
    func operations() {
        let rebase = OpState(
            kind: .rebase, description: "Rebasing main onto origin/main", oursLabel: "", theirsLabel: "")
        let finished = GitReport.operation(.finished, rebase, head: head())
        let told = WorkspaceNote(
            .success, "Finished the rebase on main", detail: "Rebasing main onto origin/main")
        #expect(finished == told)
        #expect(GitReport.operation(.aborted, nil, head: nil).title == "Aborted the operation")
    }
}
