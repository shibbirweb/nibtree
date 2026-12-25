extension WorkspaceStore {
    /// Opens the folders of a workspace file, ours or VS Code's. The ones that are gone are told and left out.
    @discardableResult
    public func openWorkspaceFile(filePath: String, isOwn: Bool = false) async -> Bool {
        let opening = beginOpening()
        let file: WorkspaceFile
        do {
            file = try await client.readWorkspaceFile(filePath: filePath)
        } catch {
            if opening == openings, !(error is CancellationError) {
                report(Self.openingProblem(filePath, Self.message(error)))
            }
            return false
        }
        guard opening == openings else {
            return false
        }
        guard !file.folders.isEmpty else {
            report(
                WorkspaceProblem(
                    source: .opening(path: filePath), title: "The workspace file lists no folders that exist",
                    detail: file.missing.joined(separator: "\n")))
            return false
        }
        return await open(
            folderPaths: file.folders, workspaceFile: filePath, missing: file.missing, isOwn: isOwn, as: opening)
    }

    /// In the banner for now: nobody would hear of it before there are toasts (part 12).
    static func missingProblem(_ missing: [String]) -> WorkspaceProblem {
        let title = missing.count == 1 ? "1 folder was not found" : "\(missing.count) folders were not found"
        return WorkspaceProblem(source: .missingFolders, title: title, detail: missing.joined(separator: "\n"))
    }

    /// Writes the folders into a workspace file, which the workspace belongs to from then on. True when it is saved.
    @discardableResult
    public func saveWorkspaceAs(filePath: String) async -> Bool {
        guard let saved = workspace else {
            return false
        }
        let session = self.session
        let target = WorkspaceFileName.toSave(filePath)
        do {
            try await client.writeWorkspaceFile(filePath: target, folders: saved.folders.map(\.root))
        } catch {
            report(.workspaceFile, title: "Could not save workspace", error)
            return false
        }
        // Another workspace is open by now: the file is written, but it is not this one's.
        guard session == self.session, let current = workspace else {
            return true
        }
        resolve(.workspaceFile)
        // It has another id now, under which the active repository is remembered too.
        let active = rememberedRepository(current.id) ?? activeRepository?.root
        workspaceFile = target
        if let active, let workspace {
            rememberRepository(workspace.id, active)
        }
        didChangeFolders(.changed)
        if current.folders.map(\.root) != saved.folders.map(\.root) {
            // A folder came or went while it was written.
            await writeLinkedFile()
        }
        tell(WorkspaceNote(.success, "Saved workspace \(workspace?.name ?? "")", detail: target))
        return true
    }

    /// Keeps a linked workspace file in step with the folders, one write after the other.
    func writeLinkedFile() async {
        guard let file = workspaceFile else {
            return
        }
        let session = self.session
        await reads.run("workspace file") { [self] in
            guard session == self.session, file == workspaceFile else {
                return
            }
            do {
                try await client.writeWorkspaceFile(filePath: file, folders: folders.map(\.root))
                resolve(.workspaceFile)
            } catch {
                report(.workspaceFile, title: "Could not update the workspace file", error)
            }
        }
    }
}
