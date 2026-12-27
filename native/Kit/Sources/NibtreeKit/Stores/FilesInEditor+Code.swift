/// What the Code menu does in the editor that has the keyboard (`src/lib/editor/editorCommands.ts`).
extension FilesInEditor {
    /// The editor of the tab that shows.
    private var shownEditor: OpenEditor? {
        tabs.shown.flatMap { file(at: $0)?.editor ?? untitled(at: $0)?.editor }
    }

    /// The view with the keyboard.
    var keyboardPane: (any EditorPane)? { shownEditor?.keyboardPane }

    /// Runs a command of the editor. Nothing happens while the keyboard is elsewhere.
    public func run(_ command: CommandId) {
        keyboardPane?.run(command)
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
