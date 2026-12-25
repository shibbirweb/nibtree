import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A FloatingFindBar scenario's props, read in `EditorNode`'s init.
    struct FloatingFindBarProps: Sendable {
        let query: String
        let options: NSearchOptions
        let counter: String
        let problem: Bool
        let label: String
        let titles: NFloatingFindBarTitles
        let toggleTitles: NSearchToggleTitles

        static func titles(_ words: [String: String]?) -> NFloatingFindBarTitles {
            NFloatingFindBarTitles(previous: words?["previous"], next: words?["next"], close: words?["close"])
        }

        @MainActor
        var view: NFloatingFindBar {
            NFloatingFindBar(
                query: .constant(query), options: .constant(options), counter: counter, problem: problem,
                label: label, titles: titles, toggleTitles: toggleTitles)
        }
    }
}
