import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A FindBar scenario's props, read in `EditorNode`'s init. JSON holds no functions, so `selectAll` and `exclude`
    /// stand for `onselectall` and `onexclude`, which show their buttons.
    struct FindBarProps: Sendable {
        let query: String
        let replacement: String
        let options: NSearchOptions
        let showReplace: Bool
        let editable: Bool
        let current: Int
        let total: Int
        let counter: String?
        let active: Bool?
        let problem: String?
        let label: String
        let titles: NFindBarTitles
        let toggleTitles: NSearchToggleTitles
        let selectAll: Bool
        let exclude: Bool

        static func options(_ on: [String: PropValue]?) -> NSearchOptions {
            NSearchOptions(
                matchCase: on?["matchCase"]?.flag ?? false, wholeWords: on?["wholeWords"]?.flag ?? false,
                regex: on?["regex"]?.flag ?? false)
        }

        static func titles(_ words: [String: String]?) -> NFindBarTitles {
            NFindBarTitles(
                previous: words?["previous"], next: words?["next"], selectAll: words?["selectAll"],
                replace: words?["replace"], replaceAll: words?["replaceAll"], exclude: words?["exclude"],
                close: words?["close"], showReplace: words?["showReplace"])
        }

        static func toggleTitles(_ words: [String: String]?) -> NSearchToggleTitles {
            NSearchToggleTitles(
                matchCase: words?["matchCase"], wholeWords: words?["wholeWords"], regex: words?["regex"])
        }

        @MainActor
        var view: NFindBar {
            NFindBar(
                query: .constant(query), replacement: .constant(replacement), options: .constant(options),
                showReplace: .constant(showReplace), editable: editable, current: current, total: total,
                counter: counter, active: active, problem: problem, label: label, titles: titles,
                toggleTitles: toggleTitles, onselectall: selectAll ? {} : nil, onexclude: exclude ? {} : nil)
        }
    }
}
