import Testing

@testable import NibtreeKit

/// The workspace's id, name and repositories as `describeWorkspace` and `unionRepos` of `repo.svelte.ts` make them.
@Suite("Open workspace")
struct OpenWorkspaceTests {
    private func workspace(_ roots: [String], file: String? = nil) -> OpenWorkspace {
        OpenWorkspace(folders: roots.map { WorkspaceFolder(root: $0, name: FilePath.split($0).name) }, file: file)
    }

    @Test("its id is the file, else the folders in their order")
    func ids() {
        #expect(workspace(["/a"]).id == "/a")
        #expect(workspace(["/b", "/a"]).id == "/b\n/a")
        #expect(workspace(["/a", "/b"], file: "/w.nibtree-workspace").id == "/w.nibtree-workspace")
    }

    @Test("its name is the file's without the suffix, else the first two folders and how many more")
    func names() {
        #expect(workspace(["/x/web"]).name == "web")
        #expect(workspace(["/x/web", "/x/日本"]).name == "web, 日本")
        #expect(workspace(["/x/web", "/x/api", "/y/c", "/y/d"]).name == "web, api +2")
        for suffix in WorkspaceFileName.suffixes {
            #expect(workspace(["/a"], file: "/x/my work\(suffix)").name == "my work")
        }
        #expect(workspace(["/a"], file: "/x/other.json").name == "other.json")
    }

    @Test("knows workspace files, and saves one with our suffix")
    func files() {
        #expect(WorkspaceFileName.isWorkspaceFile("/a/b.code-workspace"))
        #expect(!WorkspaceFileName.isWorkspaceFile("/a/b.json"))
        #expect(WorkspaceFileName.toSave("/a/b") == "/a/b.nibtree-workspace")
        #expect(WorkspaceFileName.toSave("/a/b.code-workspace") == "/a/b.code-workspace")
        #expect(WorkspaceFileName.extensions == ["nibtree-workspace", "gitmanager-workspace", "code-workspace"])
    }

    @Test("offers a file beside the first folder, or the one it has")
    func suggestions() {
        func offered(_ workspace: OpenWorkspace) -> [String] {
            let (folder, name) = WorkspaceFileName.suggestion(for: workspace)
            return [folder, name]
        }
        #expect(offered(workspace(["/x/web", "/y/api"])) == ["/x", "web-api.nibtree-workspace"])
        #expect(offered(workspace(["/my app_1.0"])) == ["/", "my-app_1.0.nibtree-workspace"])
        // As the current app: a run of other letters is one "-", also beside a "-" of the name.
        #expect(offered(workspace(["/x/a- é日b"])) == ["/x", "a--b.nibtree-workspace"])
        #expect(offered(workspace(["/x/web"], file: "/z/w.code-workspace")) == ["/z", "w.code-workspace"])
    }

    @Test("every repository once, sorted as the current app does")
    func union() {
        let lists = [
            [Samples.repo("/w/web"), Samples.repo("/w/web/ui")], [Samples.repo("/w/web-x"), Samples.repo("/w/web")],
            [Samples.repo("/a")],
        ]
        #expect(OpenWorkspace.union(lists).map(\.root) == ["/a", "/w/web", "/w/web-x", "/w/web/ui"])
        #expect(OpenWorkspace.union([]).isEmpty)
    }

    @Test("recent things: the last first, each once, 12 at most")
    func recent() {
        var state = WindowState()
        for number in 0..<14 {
            state.rememberFolder("/\(number)")
        }
        state.rememberFolder("/5")
        #expect(state.recentFolders.count == 12)
        #expect(state.recentFolders.prefix(3) == ["/5", "/13", "/12"])
        state.rememberSession(WindowContent(folderPaths: ["/a", "/b"]))
        state.rememberSession(WindowContent(folderPaths: ["/b", "/a"]))
        state.rememberSession(WindowContent(folderPaths: ["/a", "/b"]))
        #expect(state.recentWorkspaces == [["/a", "/b"], ["/b", "/a"]])
        state.rememberSession(WindowContent(folderPaths: ["/a", "/b"], workspaceFile: "/w.nibtree-workspace"))
        #expect(state.recentWorkspaceFiles == ["/w.nibtree-workspace"])
        #expect(state.recentWorkspaces.count == 2)
        #expect(state.sessionSteps == [.workspaceFile("/w.nibtree-workspace"), .folders(["/a", "/b"])])
        state.rememberSession(.nothing)
        #expect(state.sessionSteps.isEmpty)
        #expect(state.recentWorkspaceFiles.count == 1)
    }
}
