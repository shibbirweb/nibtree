import AppKit
import NibtreeCode

/// Cut, copy and paste at all carets (`doPaste` and `copiedRange` of `@codemirror/view`).
extension NCodeEditorText {
    /// The clipboard, or another one while the app is only tried: that must not touch what somebody copied.
    static var pasteboard = NSPasteboard.general
    /// What was copied last, when it was whole lines. Another text in the clipboard is none.
    private static var lastWholeLines: String?

    override func copy(_ sender: Any?) {
        _ = copyToPasteboard()
    }

    override func cut(_ sender: Any?) {
        guard isEditable else {
            return
        }
        let edits = edits
        make(edits.removed(copyToPasteboard()))
    }

    private func copyToPasteboard() -> [Range<Int>] {
        let copied = edits.copied()
        Self.lastWholeLines = copied.isWholeLines ? copied.text : nil
        Self.pasteboard.clearContents()
        Self.pasteboard.setString(copied.text, forType: .string)
        return copied.ranges
    }

    override func paste(_ sender: Any?) {
        guard isEditable, let words = Self.pasteboard.string(forType: .string) else {
            return
        }
        let text = NCodeLines.normalized(words)
        make(edits.pasted(text, isWholeLines: text == Self.lastWholeLines))
    }

    override func pasteAsPlainText(_ sender: Any?) {
        paste(sender)
    }

    /// Without a selection Copy and Cut take the line, so they are on.
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(copy(_:)): storage.length > 0
        case #selector(cut(_:)): isEditable && storage.length > 0
        default: super.validateUserInterfaceItem(item)
        }
    }
}
