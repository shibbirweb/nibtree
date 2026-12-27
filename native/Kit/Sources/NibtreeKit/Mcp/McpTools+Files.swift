/// The tools that create, rename, copy, move and trash (`src/lib/mcp/fileTools.ts`), over the Files panel's store.
extension McpTools {
    static let files: [McpTool] = [
        McpTool(
            "create_file", "Create File", in: "Files", .writes,
            "Creates an empty file like New File in the Files panel, with any missing folders on the way, and opens it "
                + "in a tab. It never replaces a file that exists.",
            McpSchema.object(
                [
                    "filePath": McpSchema.path("Absolute path of the new file, inside an open workspace folder."),
                    "open": McpSchema.flag("Open the new file in a tab. Defaults to true.", usual: true),
                ], needs: ["filePath"])
        ) { window, arguments in
            let filePath = try arguments.neededPath("filePath")
            let opens = try arguments.flag("open") ?? true
            let created = try await window.files.toolCreate(filePath, isDir: false)
            var isOpened = false
            if opens {
                // It is created, whatever its tab says.
                isOpened = (try? await window.show(created, at: nil)) != nil
            }
            return .object(["filePath": .string(created), "opened": .bool(isOpened)])
        },
        McpTool(
            "create_folder", "Create Folder", in: "Files", .writes,
            "Creates a folder like New Folder in the Files panel, with any missing folders on the way.",
            McpSchema.object(
                ["folderPath": McpSchema.path("Absolute path of the new folder, inside an open workspace folder.")],
                needs: ["folderPath"])
        ) { window, arguments in
            let folderPath = try arguments.neededPath("folderPath")
            return .object(["folderPath": .string(try await window.files.toolCreate(folderPath, isDir: true))])
        },
        McpTool(
            "rename_path", "Rename File or Folder", in: "Files", .destroys,
            "Renames a file or folder in place like Rename in the Files panel; open tabs follow it, and a file with "
                + "unsaved edits is refused. Off until the user turns it on.",
            McpSchema.object(
                [
                    "entryPath": McpSchema.path(
                        "Absolute path of the file or folder, inside an open workspace folder."),
                    "newName": McpSchema.text(
                        "The new name only, without a folder, for example \"basket.ts\".", least: 1,
                        most: FileNames.mostBytes),
                ], needs: ["entryPath", "newName"])
        ) { window, arguments in
            let entryPath = try arguments.neededPath("entryPath")
            let newName = try arguments.neededText("newName", most: FileNames.mostBytes)
            return McpTools.json(try await window.files.toolRename(entryPath, to: newName))
        },
        McpTool(
            "copy_paths", "Copy Files", in: "Files", .writes,
            "Copies files and folders into a folder like Copy and Paste in the Files panel. A taken name gets a copy "
                + "name such as \"cart copy.ts\", so nothing is replaced.",
            McpSchema.object(
                [
                    "paths": McpSchema.paths(
                        "Absolute paths of the files and folders to copy, inside open workspace folders."),
                    "targetFolder": McpSchema.path(
                        "Absolute path of the folder to copy into, inside an open workspace folder."),
                ], needs: ["paths", "targetFolder"])
        ) { window, arguments in
            let paths = try arguments.neededPaths("paths")
            let targetFolder = try arguments.neededPath("targetFolder")
            return .object(["created": .texts(try await window.files.toolCopy(paths, into: targetFolder))])
        },
        McpTool(
            "move_paths", "Move Files", in: "Files", .destroys,
            "Moves files and folders into a folder like Cut and Paste in the Files panel; open tabs follow, a taken "
                + "name stops the move and unsaved edits are refused. Off until the user turns it on.",
            McpSchema.object(
                [
                    "paths": McpSchema.paths(
                        "Absolute paths of the files and folders to move, inside open workspace folders."),
                    "targetFolder": McpSchema.path(
                        "Absolute path of the folder to move into, inside an open workspace folder."),
                ], needs: ["paths", "targetFolder"])
        ) { window, arguments in
            let paths = try arguments.neededPaths("paths")
            let targetFolder = try arguments.neededPath("targetFolder")
            guard let moves = try await window.files.toolMove(paths, into: targetFolder) else {
                return .object(["moved": .array([]), "note": .string("Everything is in that folder already")])
            }
            return .object(["moved": .array(moves.map { McpTools.json($0) })])
        },
        McpTool(
            "trash_paths", "Move to Trash", in: "Files", .destroys,
            "Moves files and folders to the system Trash like Move to Trash in the Files panel (never deletes them) "
                + "and closes their tabs; unsaved edits are refused. Off until the user turns it on.",
            McpSchema.object(
                [
                    "paths": McpSchema.paths(
                        "Absolute paths of the files and folders to move to the Trash, inside open workspace folders.")
                ], needs: ["paths"])
        ) { window, arguments in
            let paths = try arguments.neededPaths("paths")
            return .object(["trashed": .texts(try await window.files.toolTrash(paths))])
        },
    ]

    private static func json(_ move: WorkspacePaths.Move) -> JSONValue {
        .object(["from": .string(move.from), "to": .string(move.to)])
    }
}
