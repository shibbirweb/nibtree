import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `src/lib/views/changes/sync.test.ts` about the row's button.
@Suite("Row sync")
struct RowSyncTests {
    private func head(
        branch: String? = "main", unborn: Bool = false, upstream: String? = "origin/main", ahead: Int = 0,
        behind: Int = 0
    ) -> HeadInfo {
        HeadInfo(
            branch: branch, shortId: "abc1234", unborn: unborn, upstream: upstream, ahead: ahead, behind: behind)
    }

    @Test("is hidden only without a branch")
    func hidden() {
        #expect(RowSync(nil) == .hidden)
        #expect(RowSync(head(branch: nil)) == .hidden)
        #expect(RowSync(head(unborn: true)) == .hidden)
        #expect(RowSync(head()) == .sync(pull: 0, push: 0, upstream: "origin/main"))
        #expect(RowSync.hidden.tooltip.isEmpty)
    }

    @Test("publishes a branch without an upstream")
    func publishes() {
        let sync = RowSync(head(upstream: nil, ahead: 3))
        #expect(sync == .publish(branch: "main"))
        #expect(sync.tooltip == "Publish Branch: push main to the remote and track it")
        #expect(sync.badge.isEmpty)
    }

    @Test("shows counts in the tooltip and the badge")
    func counts() {
        let both = RowSync(head(ahead: 1, behind: 2))
        #expect(both.tooltip == "Pull 2 commits from origin/main, then push 1 commit to origin/main")
        #expect(both.badge == "2\u{2193} 1\u{2191}")
        #expect(RowSync(head(ahead: 3)).badge == "3\u{2191}")
        #expect(RowSync(head(ahead: 1)).tooltip == "Push 1 commit to origin/main")
        #expect(RowSync(head(behind: 1)).tooltip == "Pull 1 commit from origin/main")
    }

    @Test("still offers a sync when in step")
    func inStep() {
        #expect(RowSync(head()).tooltip == "Sync Changes: pull from origin/main, then push")
        #expect(RowSync(head()).badge.isEmpty)
    }
}

/// The cases of `src/lib/views/repoSelection.test.ts`. The kinds of tabs are cases here, not paths to read.
@Suite("Repository picks")
struct RepoPicksTests {
    private let repos = [
        Samples.repo("/work/web", relativePath: "web"),
        Samples.repo("/work/web/vendor/lib", relativePath: "web/vendor/lib"),
        Samples.repo("/work/api", relativePath: "api"),
    ]

    private func screen(_ content: ScreenContent) -> ScreenRepository {
        RepoPicks.screenRepository(of: content, in: repos)
    }

    @Test("follows a file to the deepest repository, and says outside for one in none")
    func files() {
        #expect(screen(.file(path: "/work/web/src/app.ts")) == .repository(root: "/work/web"))
        #expect(screen(.file(path: "/work/web/vendor/lib/a.c")) == .repository(root: "/work/web/vendor/lib"))
        #expect(screen(.file(path: "/work/notes.md")) == .outside)
    }

    @Test("follows a repository's tab, a terminal's folder and the selected change, unless it is gone")
    func others() {
        #expect(screen(.tab(repoRoot: "/work/api")) == .repository(root: "/work/api"))
        #expect(screen(.tab(repoRoot: "/gone")) == .active)
        #expect(screen(.terminal(folder: "/work/api/src")) == .repository(root: "/work/api"))
        #expect(screen(.terminal(folder: nil)) == .active)
        #expect(screen(.terminal(folder: "/tmp")) == .active)
        #expect(screen(.change(repoRoot: "/work/api")) == .repository(root: "/work/api"))
        #expect(screen(.change(repoRoot: nil)) == .active)
        #expect(screen(.nothing) == .active)
    }

    @Test("moves the active repository only when the screen moves to another")
    func follower() {
        var follower = ScreenFollower()
        #expect(follower.moved(to: .active) == nil)
        #expect(follower.moved(to: .repository(root: "/a")) == "/a")
        #expect(follower.moved(to: .repository(root: "/a")) == nil)
        #expect(follower.moved(to: .outside) == nil)
        #expect(follower.moved(to: .repository(root: "/a")) == "/a")
    }

    @Test("lists Auto first, then each repository with its branch and folder, and marks the choice")
    func items() {
        let detached = RepoStatus(
            head: Samples.head(branch: nil, shortId: "1a2b3c4"), op: Samples.status([]).op, bisect: nil, files: [])
        let statuses = ["/work/web": Samples.status([]), "/work/api": detached]
        let auto = RepoPicks.items(repos, statuses: statuses, isAuto: true, activeRoot: "/work/web")
        #expect(auto.map(\.value) == [RepoPicks.auto, "/work/web", "/work/web/vendor/lib", "/work/api"])
        #expect(auto.map(\.label) == ["Auto", "web", "lib", "api"])
        #expect(auto.map(\.group) == [nil, "Repositories", "Repositories", "Repositories"])
        #expect(auto.map(\.description) == [
            "selected  follows the open tab", "main", "web/vendor/lib", "detached 1a2b3c4",
        ])
        let picked = RepoPicks.items(repos, statuses: statuses, isAuto: false, activeRoot: "/work/api")
        #expect(picked.map(\.description) == [
            "follows the open tab", "main", "web/vendor/lib", "selected  detached 1a2b3c4",
        ])
    }
}

/// The cases of `src/lib/update/releases.test.ts` about the issue forms.
@Suite("Project links")
struct ProjectLinksTests {
    private func fields(_ link: String) throws -> [String: String] {
        let items = try #require(URLComponents(string: link)?.queryItems)
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    @Test("fills in the bug form")
    func bug() throws {
        let link = ProjectLinks.bugReport(version: "0.2.0-beta.1+é", system: "macOS 14.5")
        #expect(link.hasPrefix("https://github.com/shibbirweb/nibtree/issues/new?template=bug_report.yml&"))
        #expect(!link.contains("+"))
        #expect(try fields(link) == [
            "template": "bug_report.yml", "labels": "bug", "version": "0.2.0-beta.1+é", "platform": "macOS 14.5",
        ])
        #expect(try fields(ProjectLinks.bugReport(version: nil, system: "macOS"))["version"] == nil)
        #expect(try fields(ProjectLinks.featureRequest)["template"] == "feature_request.yml")
    }

    @Test("names the system with its version, a patch only when there is one")
    func system() {
        let version = { (patch: Int) in
            OperatingSystemVersion(majorVersion: 15, minorVersion: 4, patchVersion: patch)
        }
        #expect(ProjectLinks.system(version(1)) == "macOS 15.4.1")
        #expect(ProjectLinks.system(version(0)) == "macOS 15.4")
    }
}
