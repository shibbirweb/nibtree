/// What the File menu does with the texts.
extension FilesInEditor {
    /// File > Save, for the tab that shows.
    public func save() async {
        guard let shown = tabs.shown else {
            return
        }
        if let file = file(at: shown) {
            await file.save()
        } else {
            await untitled(at: shown)?.save()
        }
    }

    /// File > Save All. Each Untitled text asks for its place, one after the other.
    public func saveAll() async {
        let dirty = tabs.all.filter(\.isDirty).map(\.path)
        for tabPath in dirty {
            // One with a kept text that did not show yet.
            open(tabPath)
        }
        let saves = dirty.compactMap { file(at: $0) }.map { file in
            Task { await file.save(isQuiet: true) }
        }
        var count = 0
        for save in saves {
            count += await save.value ? 1 : 0
        }
        for text in dirty.compactMap({ untitled(at: $0) }) {
            count += await text.save() ? 1 : 0
        }
        if count > 0 {
            host.tell(.success, count == 1 ? "Saved 1 file" : "Saved \(count) files")
        }
    }

    /// File > Revert File.
    public func revert() async {
        guard let shown = tabs.shown else {
            return
        }
        if let file = file(at: shown) {
            await file.revert()
        } else {
            await untitled(at: shown)?.revert()
        }
    }

    /// Copies a file's path in its workspace folder.
    public func copyPath(of filePath: String) {
        let path = host.folder(of: filePath).map { WorkspacePaths.relative(to: $0, filePath) } ?? filePath
        if tabs.copyText(path) {
            host.tell(.success, "Copied relative path")
        } else {
            host.tell(.error, "Could not copy")
        }
    }
}
