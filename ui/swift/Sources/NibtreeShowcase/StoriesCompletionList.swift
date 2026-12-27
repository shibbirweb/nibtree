import NibtreeUI
import SwiftUI

/// The words an editor offers for "re", and more rows than fit.
struct CompletionListStory: View {
    @State private var selected = 1

    private static let items = [
        NCompletionItem("return", type: .keyword, ranges: [0..<2]), NCompletionItem("readFile", ranges: [0..<2]),
        NCompletionItem("removeItem", type: .method, ranges: [0..<2]),
        NCompletionItem("Request", type: .class, ranges: [0..<2]),
        NCompletionItem("RETRIES", type: .constant, ranges: [0..<2]),
    ]

    var body: some View {
        NStack(gap: .md) {
            NCompletionList(items: Self.items, selected: selected) { selected = $0 }
            NText("More rows than fit", tone: .dim)
            NCompletionList(items: (0..<40).map { NCompletionItem("value\($0)") }, selected: 12, label: "Many words")
        }
    }
}
