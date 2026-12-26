import Testing

@testable import NibtreeKit

/// The cases of `fileToolbar.test.ts` and of `formatSize`, and the path over the text.
@Suite("File toolbar")
struct FileToolbarTests {
    private func placed(
        _ placement: FileToolbarPlacement = .top, isPlain: Bool = false,
        _ change: (inout FileToolbar) -> Void = { _ in }
    ) -> FileToolbar {
        var switches = FileToolbar()
        change(&switches)
        return switches.placed(placement, hasGitTools: !isPlain, isMarkdown: !isPlain)
    }

    private func turnOff(_ bar: inout FileToolbar) {
        bar.breadcrumbs = false
        bar.badges = false
        bar.changes = false
        bar.blame = false
        bar.copyPath = false
        bar.markdownView = false
        bar.markdownFormat = false
    }

    @Test("shows what belongs to the file")
    func parts() {
        #expect(placed() == FileToolbar())
        let plain = placed(.bottom, isPlain: true)
        #expect(plain.isShown && plain.breadcrumbs && plain.badges && plain.copyPath)
        #expect(!plain.changes && !plain.blame && !plain.markdownView && !plain.markdownFormat)
    }

    @Test("follows each switch")
    func switches() {
        let parts = placed { bar in
            bar.breadcrumbs = false
            bar.blame = false
            bar.markdownView = false
        }
        #expect(parts.isShown && !parts.breadcrumbs && !parts.blame && !parts.markdownView)
        #expect(parts.changes && parts.copyPath)
        var preferences = Preferences()
        preferences[Preferences.fileToolbarCopyPath] = false
        #expect(!FileToolbar(preferences, hasGitTools: true, isMarkdown: true).copyPath)
        #expect(FileToolbar(preferences, hasGitTools: true, isMarkdown: true).blame)
    }

    @Test("there is no bar when it is hidden or empty, but the row to format stays")
    func hidden() {
        let hidden = placed(.none)
        #expect(!hidden.isShown && !hidden.breadcrumbs && !hidden.changes && hidden.markdownFormat)
        #expect(!placed(.top) { turnOff(&$0) }.isShown)
        let onlyGit = placed(.top, isPlain: true) { bar in
            turnOff(&bar)
            bar.changes = true
            bar.blame = true
        }
        #expect(!onlyGit.isShown)
    }

    @Test("sizes in bytes, KB and MB")
    func sizes() {
        #expect(FileSize.text(512) == "512 B")
        #expect(FileSize.text(2048) == "2.0 KB")
        #expect(FileSize.text(5_767_168) == "5.5 MB")
    }

    @Test("the path goes from the workspace down to the file, with its repositories")
    func crumbs() {
        let folders = [
            WorkspaceFolder(root: "/w/é", name: "é", repositoryRoots: ["/w/é", "/w/é/a/b"]),
            WorkspaceFolder(root: "/v", name: "v", repositoryRoots: []),
        ]
        let crumbs = { (path: String, folders: [WorkspaceFolder]) in
            FileCrumb.all(of: path, in: folders, workspaceName: "both", repoRoots: ["/w/é", "/w/é/a/b"])
        }
        let all = crumbs("/w/é/a/b/c.ts", folders)
        #expect(all.map(\.name) == ["both", "é", "a", "b", "c.ts"])
        #expect(all.map(\.kind) == [.workspace, .folder, .directory, .directory, .file])
        #expect(all.map(\.isRepository) == [false, true, false, true, false])
        #expect(all.last?.path == "/w/é/a/b/c.ts")
        #expect(crumbs("/v/a.ts", [folders[1]]).map(\.name) == ["v", "a.ts"])
        #expect(crumbs("/elsewhere/a.ts", folders).map(\.name) == ["both", "é"])
        #expect(crumbs("/a.ts", []).isEmpty)
    }
}
