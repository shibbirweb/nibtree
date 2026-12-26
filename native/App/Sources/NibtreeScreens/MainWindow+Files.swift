import NibtreeKit

extension MainWindow {
    /// Opens a file in the editor, with `pin` in a tab that stays. The one door for it: tabs come with part 16 and the
    /// file's text with part 17, so for now the window only knows which file it is.
    public func openFile(_ path: String, pin: Bool = false) {
        files.follow(openedFile: path)
    }

    /// What a picture still waits for, in words, or nil.
    public var unfinished: String? {
        store.unfinished ?? files.unfinished ?? FileIcons.store.unfinished
    }
}
