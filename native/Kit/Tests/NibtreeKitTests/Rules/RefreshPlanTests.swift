import Testing

@testable import NibtreeKit

/// The cases of `src/lib/stores/refreshPlan.test.ts`.
@Suite("Refresh plan")
struct RefreshPlanTests {
    private func repoEvent(
        refs: Bool = false, config: Bool = false, index: Bool = false, opState: Bool = false, workTree: Bool = false,
        structure: Bool = false, attributes: Bool = false
    ) -> RepoChangedEvent {
        RepoChangedEvent(
            repoPath: "/w", refs: refs, config: config, index: index, opState: opState, workTree: workTree,
            structure: structure, attributes: attributes)
    }

    private func workspaceEvent(
        reposChanged: Bool = false, structure: Bool = false, outsideRepos: Bool = false
    ) -> WorkspaceChangedEvent {
        WorkspaceChangedEvent(
            workspaceRoot: "/w", reposChanged: reposChanged, structure: structure, outsideRepos: outsideRepos)
    }

    @Test("reads the branches only for refs and config changes")
    func repository() {
        let statusOnly = [
            repoEvent(index: true), repoEvent(workTree: true), repoEvent(workTree: true, structure: true),
            repoEvent(opState: true),
        ]
        for event in statusOnly {
            #expect(RefreshPlan.repository(event) == RefreshPlan.Repository(status: true, refs: false))
        }
        for event in [repoEvent(refs: true), repoEvent(config: true, index: true)] {
            #expect(RefreshPlan.repository(event) == RefreshPlan.Repository(status: true, refs: true))
        }
    }

    @Test("the tree changes with HEAD, the index, entries and attributes, not with a content edit")
    func treeChanged() {
        #expect(!RefreshPlan.treeChanged(repoEvent(workTree: true)))
        #expect(!RefreshPlan.treeChanged(repoEvent(config: true, opState: true)))
        #expect(RefreshPlan.treeChanged(repoEvent(refs: true)))
        #expect(RefreshPlan.treeChanged(repoEvent(index: true)))
        #expect(RefreshPlan.treeChanged(repoEvent(workTree: true, structure: true)))
        #expect(RefreshPlan.treeChanged(repoEvent(workTree: true, attributes: true)))
    }

    @Test("lists the Files panel again only when entries come and go")
    func workspace() {
        #expect(
            RefreshPlan.workspace(workspaceEvent(outsideRepos: true))
                == RefreshPlan.Workspace(listing: false, looseFiles: true, rescan: false))
        #expect(
            RefreshPlan.workspace(workspaceEvent(structure: true))
                == RefreshPlan.Workspace(listing: true, looseFiles: true, rescan: false))
        #expect(
            RefreshPlan.workspace(workspaceEvent(reposChanged: true))
                == RefreshPlan.Workspace(listing: true, looseFiles: true, rescan: true))
    }

    private func fallback(repoRoots: [String], watcherEventAt: Int) -> RefreshPlan.WriteFallback {
        let reads = ["/a": 5, "/b": 12]
        return RefreshPlan.writeFallback(
            writtenAt: 10, repoRoots: repoRoots, statusReadAt: { reads[$0] ?? 0 }, watcherEventAt: watcherEventAt)
    }

    @Test("after a write: nothing once the watcher told of it, else what was not read since")
    func writeFallback() {
        #expect(
            fallback(repoRoots: ["/b"], watcherEventAt: 11) == RefreshPlan.WriteFallback(statusOf: [], files: false))
        #expect(
            fallback(repoRoots: ["/a", "/b", "/c"], watcherEventAt: 11)
                == RefreshPlan.WriteFallback(statusOf: ["/a", "/c"], files: false))
        #expect(fallback(repoRoots: [], watcherEventAt: 9) == RefreshPlan.WriteFallback(statusOf: [], files: true))
    }
}
