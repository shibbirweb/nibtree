import Testing

@testable import NibtreeKit

/// The cases of `fileOps.test.ts`, on macOS, and the lines of the menus.
@Suite("File operations")
struct FileOpsTests {
    private let file = TreeEntry(name: "cart.ts", path: "/w/src/cart.ts")
    private let folder = TreeEntry(name: "src", path: "/w/src", isDir: true)
    private let root = TreeEntry(name: "w", path: "/w", isDir: true, isFolderRoot: true)
    private let gone = TreeEntry(name: "old.ts", path: "/w/old.ts", deleted: true)

    private func ops(_ targets: [TreeEntry], canPaste: Bool = true) -> [[String]] {
        FileOps.groups(for: targets, canPaste: canPaste).map { group in
            group.map { "\($0.op.rawValue)\($0.isDisabled ? " (off)" : "")" }
        }
    }

    @Test("offers everything for one file or folder, and Paste only once something was cut or copied")
    func one() {
        let expected = [["newFile", "newFolder"], ["cut", "copy", "paste", "duplicate"], ["rename", "trash"]]
        #expect(ops([file]) == expected)
        #expect(ops([folder]) == expected)
        #expect(ops([file], canPaste: false)[1] == ["cut", "copy", "paste (off)", "duplicate"])
        #expect(ops([root]) == [["newFile", "newFolder"], ["paste"]])
    }

    @Test("offers less for several rows, and nothing for deleted ones or none")
    func several() {
        #expect(ops([file, folder]) == [["cut", "copy", "paste"], ["trash"], ["copyPaths"]])
        #expect(ops([root, file], canPaste: false) == [["cut", "copy", "paste (off)"], ["trash"], ["copyPaths"]])
        #expect(ops([root, TreeEntry(name: "v", path: "/v", isDir: true, isFolderRoot: true)]) == [["paste"]])
        #expect(ops([gone]).isEmpty && ops([file, gone]).isEmpty && ops([]).isEmpty)
    }

    @Test("keeps workspace folders and deleted rows out of moves, and what lies in another selected folder")
    func targets() {
        #expect(FileOps.movable([root, file, gone, folder]) == [file, folder])
        #expect(FileOps.movablePaths([root, folder, file, gone]) == ["/w/src"])
        #expect(FileOps.targetFolder(folder, fallback: nil) == "/w/src")
        #expect(FileOps.targetFolder(root, fallback: nil) == "/w")
        #expect(FileOps.targetFolder(file, fallback: nil) == "/w/src")
        #expect(FileOps.targetFolder(nil, fallback: "/w") == "/w")
        #expect(FileOps.targetFolder(nil, fallback: nil) == nil)
    }

    @Test("knows its keys, and leaves others and more held keys alone")
    func keys() {
        let command = { (name: FileKey.Name) in FileOps.keyOp(FileKey(name, command: true)) }
        #expect(command(.letter("c")) == .run(.copy))
        #expect(command(.letter("x")) == .run(.cut))
        #expect(command(.letter("V")) == .run(.paste))
        #expect(command(.letter("d")) == .run(.duplicate))
        #expect(command(.backspace) == .run(.trash))
        #expect(FileOps.keyOp(FileKey(.delete)) == .run(.trash))
        #expect(FileOps.keyOp(FileKey(.f2)) == .run(.rename))
        #expect(FileOps.keyOp(FileKey(.f6, shift: true)) == .run(.rename))
        #expect(FileOps.keyOp(FileKey(.escape)) == .clearCut)
        let others = [
            FileKey(.letter("c")), FileKey(.letter("c"), control: true), FileKey(.letter("a"), command: true),
            FileKey(.letter("c"), command: true, shift: true), FileKey(.letter("d"), command: true, option: true),
            FileKey(.backspace), FileKey(.f2, command: true), FileKey(.f6), FileKey(.delete, shift: true),
        ]
        for key in others {
            #expect(FileOps.keyOp(key) == nil, "\(key)")
        }
        #expect(FileOp.trash.keys.map { KeyText.symbols($0) } == "⌘⌫")
        #expect(FileOp.newFile.keys == nil)
    }

    // MARK: The menus

    private func words(_ lines: [FilesMenuLine]) -> [String] {
        lines.map { line in
            switch line {
            case .separator: "-"
            case .item(let item): item.label + (item.hint.map { " \($0)" } ?? "") + (item.isDisabled ? " (off)" : "")
            case .ignore(let menu): ([IgnoreMenu.label] + menu.choices.map(\.pattern)).joined(separator: " ")
            }
        }
    }

    private let operations = [
        "-", "New File...", "New Folder...", "-", "Cut ⌘X", "Copy ⌘C", "Paste ⌘V (off)", "Duplicate ⌘D", "-",
        "Rename... F2", "Move to Trash ⌘⌫",
    ]
    private let ending = ["-", "Reveal in Finder", "Open in Integrated Terminal (off)", "-", "Copy Path"]

    @Test("the menu of a file; what a later part brings is off")
    func fileMenu() {
        var row = FilesMenu.Row()
        row.pathInRepository = "src/cart.ts"
        row.relativePath = "src/cart.ts"
        row.isConflicted = true
        let menu = FilesMenu(canPaste: false)
        let all: [[String]] = [
            [
                "Open", "Open Preview", "Open to the Side", "Show Local History (off)",
                "Resolve Conflict... (off)", "-", "Select for Compare (off)",
            ], operations, ["-", "Add to .gitignore /src/cart.ts /src/ *.ts"], ending, ["Copy Relative Path"],
        ]
        #expect(words(menu.lines(for: file, row)) == all.flatMap { $0 })
        row = FilesMenu.Row()
        row.splitEditor = false
        row.relativePath = "a"
        let fewer: [[String]] = [
            ["Open", "Open Preview", "Show Local History (off)", "-", "Select for Compare (off)"], operations, ending,
            ["Copy Relative Path"],
        ]
        #expect(words(menu.lines(for: file, row)) == fewer.flatMap { $0 })
    }

    @Test("the menu of a folder, a repository, a workspace folder and a deleted file")
    func otherMenus() {
        let menu = FilesMenu(canPaste: false)
        var row = FilesMenu.Row()
        row.relativePath = "src"
        let plain = words(menu.lines(for: folder, row))
        #expect(plain.prefix(3) == ["Expand", "Show Recently Deleted (off)", "Initialize Repository Here"])
        row.pathInRepository = ""
        row.isExpanded = true
        let repository = TreeEntry(name: "src", path: "/w/src", isDir: true, isRepo: true)
        let ofRepository = words(menu.lines(for: repository, row))
        #expect(ofRepository.prefix(3) == ["Collapse", "Show Recently Deleted (off)", "Set as Active Repository"])
        #expect(!ofRepository.contains { $0.hasPrefix("Add to .gitignore") })
        row.isActive = true
        #expect(words(menu.lines(for: repository, row))[2] == "Active Repository (off)")
        row = FilesMenu.Row()
        let ofRoot: [[String]] = [
            [
                "Expand", "Show Recently Deleted (off)", "Initialize Repository Here", "-",
                "Add Folder to Workspace...", "Remove Folder from Workspace", "-", "New File...", "New Folder...", "-",
                "Paste ⌘V (off)",
            ], ending, ["Copy Relative Path (off)"],
        ]
        #expect(words(menu.lines(for: root, row)) == ofRoot.flatMap { $0 })
        row.pathInRepository = "old.ts"
        row.relativePath = "old.ts"
        #expect(
            words(menu.lines(for: gone, row)) == [
                "Show in Changes", "Show Local History (off)", "-", "Copy Path", "Copy Relative Path",
            ])
    }

    @Test("the menu of several rows, and the one below the rows")
    func severalMenu() {
        let menu = FilesMenu(canPaste: true)
        let several = ["Cut ⌘X", "Copy ⌘C", "Paste ⌘V", "-", "Move to Trash ⌘⌫", "-", "Copy Paths"]
        #expect(words(menu.lines(forSeveral: [file, folder])) == several)
        let other = TreeEntry(name: "b.ts", path: "/w/b.ts")
        #expect(words(menu.lines(forSeveral: [file, other])) == ["Compare Selected (off)", "-"] + several)
        #expect(menu.lines(forSeveral: [file, gone]).isEmpty == false)
        #expect(words(menu.lines(below: root)) == ["New File...", "New Folder...", "-", "Paste ⌘V"])
    }
}
