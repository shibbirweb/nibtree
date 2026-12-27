import NibtreeKit
import NibtreeUI
import SwiftUI

/// The find and replace bar over the text of an editor (`src/lib/editor/FindBar.svelte`).
struct EditorFindBar: View {
    let pane: NCodePane
    let settings: SettingsStore

    private var finder: NCodeFinder { pane.finder }

    var body: some View {
        NFindBar(
            query: Binding(get: { finder.search }, set: { finder.search = $0 }),
            replacement: Binding(get: { finder.replacement }, set: { finder.replacement = $0 }),
            options: Binding(get: { finder.options }, set: { finder.options = $0 }),
            showReplace: Binding(get: { finder.isReplaceOpen }, set: { _ in finder.toggleReplace() }),
            editable: finder.canReplace, counter: finder.counter, active: finder.isActive, problem: finder.problem,
            titles: titles, toggleTitles: Self.toggleTitles,
            onkeydown: { finder.press($0, in: $1) || (pane.window as? MainWindow)?.runFindKey($0) ?? false },
            onnext: { finder.next() }, onprevious: { finder.previous() }, onreplace: { finder.replace() },
            onreplaceall: { finder.replaceAll() }, onselectall: { finder.selectAll() },
            onexclude: { finder.exclude() }, onclose: { finder.close() }
        )
        .control(finder.control)
    }

    /// Their keys work in the bar only, whatever the menu's are now.
    private static func words(_ title: String, _ keys: String) -> String { "\(title) (\(KeyText.words(keys)))" }

    private var titles: NFindBarTitles {
        NFindBarTitles(
            previous: Self.words("Previous Occurrence", "Shift+Enter"), next: Self.words("Next Occurrence", "Enter"),
            selectAll: CommandId.editSelectAllOccurrences.words(
                after: "Select All Occurrences", settings.customKeys),
            replace: Self.words("Replace", "Enter"),
            replaceAll: Self.words("Replace All", "CmdOrCtrl+Shift+Enter"), close: Self.words("Close", "Escape"))
    }

    /// Also of the Text tab of Search Everywhere.
    static let toggleTitles = NSearchToggleTitles(
        matchCase: words("Match Case", "Alt+C"), wholeWords: words("Words", "Alt+W"), regex: words("Regex", "Alt+X"))
}
