/// What the File menu does with the texts.
extension FilesInEditor {
    /// What the tab of a picture says until part 56 shows it.
    public static let mediaText = "Pictures and PDFs are not shown yet."

    /// What a tab says in place of its text, if it does.
    func shownInstead(of tabPath: String) -> String? {
        if TabKind.isFile(tabPath), FileLanguage.isMedia(tabPath) {
            return Self.mediaText
        }
        return file(at: tabPath)?.shownInstead ?? untitled(at: tabPath)?.problem
    }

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
