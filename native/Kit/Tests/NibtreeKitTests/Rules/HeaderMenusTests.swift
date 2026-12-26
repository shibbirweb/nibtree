import Testing

@testable import NibtreeKit

/// The lines of `workspaceMenu` and `repoPickerMenu` in `src/lib/views/Header.svelte`.
@Suite("Header menus")
struct HeaderMenusTests {
    private func workspace(_ roots: [String], file: String? = nil) -> OpenWorkspace {
        OpenWorkspace(folders: roots.map { WorkspaceFolder(root: $0, name: FilePath.split($0).name) }, file: file)
    }

    /// Each line as "label | hint", a separator as "-".
    private func words(_ lines: [HeaderMenuLine]) -> [String] {
        lines.map { line in
            switch line {
            case .separator: "-"
            case .submenu(let title, _): "\(title) >"
            case .item(let item): item.hint.map { "\(item.label) | \($0)" } ?? item.label
            }
        }
    }

    @Test("one folder")
    func oneFolder() {
        let expected = [
            "New Window", "Open Folder...", "Open Folder in New Window...", "Open Workspace from File...",
            "Add Folder to Workspace...", "Save Workspace to File...", "-", "Scan for Repositories", "Close Folder",
        ]
        #expect(words(HeaderMenus.workspace(workspace(["/a"]))) == expected)
    }

    @Test("several folders and a workspace file")
    func severalFolders() {
        let lines = HeaderMenus.workspace(workspace(["/Users/me/web", "/srv/é"], file: "/Users/me/w.code-workspace"))
        let expected = [
            "Save Workspace As... | ~/w.code-workspace", "-", "Remove \"web\" from Workspace | ~/web",
            "Remove \"é\" from Workspace | /srv/é", "-", "Scan for Repositories", "Close Workspace",
        ]
        #expect(words(lines).suffix(7) == expected[...])
        #expect(
            lines.contains { line in
                if case .item(let item) = line {
                    return item.action == .removeFolder(root: "/srv/é")
                }
                return false
            })
    }

    @Test("repositories: the active one checked, a path that says more, and the count of changes")
    func repositories() {
        let repos = [
            Samples.repo("/w/web", relativePath: "web"), Samples.repo("/w/apps/api", relativePath: "apps/api"),
            Samples.repo("/w/libs/ui", relativePath: "libs/ui"),
        ]
        let two = Samples.status([Samples.file("a"), Samples.file("b")])
        let lines = HeaderMenus.repositories(
            repos, activeRoot: "/w/apps/api",
            statuses: ["/w/web": two, "/w/apps/api": two, "/w/libs/ui": Samples.status([])])
        #expect(words(lines) == ["web | 2", "api | apps/api 2", "ui | libs/ui", "-", "Scan for Repositories"])
        let checks = lines.compactMap { line -> Bool? in
            if case .item(let item) = line {
                return item.isChecked
            }
            return nil
        }
        #expect(checks == [false, true, false])
    }

    @Test("the repository's button shows unless the workspace is simply one repository")
    func shows() {
        let one = workspace(["/w"])
        #expect(!HeaderMenus.showsRepositories(one, []))
        #expect(!HeaderMenus.showsRepositories(one, [Samples.repo("/w")]))
        // The folder is inside the repository, or the repository inside the folder.
        #expect(HeaderMenus.showsRepositories(one, [Samples.repo("/")]))
        #expect(HeaderMenus.showsRepositories(one, [Samples.repo("/w/a")]))
        #expect(HeaderMenus.showsRepositories(one, [Samples.repo("/w"), Samples.repo("/w/a")]))
    }

    @Test("a home folder is ~")
    func homes() {
        #expect(FilePath.short("/Users/me/a/b") == "~/a/b")
        #expect(FilePath.short("/Users/日本") == "~")
        #expect(FilePath.short("/Users/") == "/Users/")
        #expect(FilePath.short("/srv/Users/me") == "/srv/Users/me")
    }
}
