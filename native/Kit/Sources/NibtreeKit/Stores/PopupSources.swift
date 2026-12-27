/// What the popups of a window ask the core with: one of each, and one popup at a time uses them.
@MainActor
struct PopupSources {
    let files: FileSearch
    let symbols: SymbolSearch
    let texts: TextSearch
    let replace: ReplaceInFiles

    init(texts open: FilesInEditor, retryDelay: Duration = .milliseconds(250)) {
        files = FileSearch(workspace: open.workspace, retryDelay: retryDelay)
        symbols = SymbolSearch(files: files, retryDelay: retryDelay)
        texts = TextSearch(workspace: open.workspace)
        replace = ReplaceInFiles(texts: open)
    }

    /// A popup opens, and hears of every change.
    func open(onChange: @escaping () -> Void) {
        files.open(onChange: onChange)
        symbols.onChange = onChange
    }

    func close() {
        replace.leave()
        texts.close()
        symbols.close()
        files.close()
    }
}
