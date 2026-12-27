/// What the Code menu does in the editor that has the keyboard (`src/lib/editor/editorCommands.ts`).
extension FilesInEditor {
    /// The editor of the tab that shows.
    private var shownEditor: OpenEditor? {
        editor(of: tabs.shown)
    }

    /// The view with the keyboard.
    public var keyboardPane: (any EditorPane)? { shownEditor?.keyboardPane }

    /// The view with the keyboard in its text or in its find bar.
    var findPane: (any EditorPane)? { shownEditor?.findPane }

    /// Runs a command of the editor. Nothing happens while the keyboard is elsewhere. Those of Find also work in its bar.
    public func run(_ command: CommandId) {
        (CommandId.findCommands.contains(command) ? findPane : keyboardPane)?.run(command)
    }

    /// Code > Go to Line. The file may have changed or closed while it was asked.
    public func goToLine() async {
        guard let editor = shownEditor, let pane = editor.keyboardPane, let text = editor.text else {
            return
        }
        let answer = await host.dialogs.prompt(.goToLine(from: pane.place, lineCount: text.lineCount))
        guard editor.panes.values.contains(where: { $0 === pane }), let now = editor.text else {
            return
        }
        if let answer, let target = LineTarget(answer.text, lineCount: now.lineCount) {
            pane.show(line: target.line - 1, column: target.column - 1)
        }
        pane.focus()
    }
}
