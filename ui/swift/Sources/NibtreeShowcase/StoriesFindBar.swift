import NibtreeUI
import SwiftUI

/// A bar over a short text, one with Replace open in a narrow pane, and a read-only one with a notice.
struct FindBarStory: View {
    private static let text = "const total = cart.total();\nconst tax = total * rate;\nreturn total + tax;"
    @State private var query = "total"
    @State private var replacement = "sum"
    @State private var options = NSearchOptions()
    @State private var replacing = true
    @State private var current = 1
    @State private var event = "Nothing yet"
    @State private var control = NFindBarControl()

    private var problem: String? {
        options.regex && (try? NSRegularExpression(pattern: query)) == nil ? "Bad regex" : nil
    }

    private var total: Int {
        query.isEmpty || problem != nil ? 0 : Self.text.components(separatedBy: query).count - 1
    }

    var body: some View {
        let total = total
        NStack(gap: .sm) {
            NFindBar(
                query: $query, options: $options, current: min(current, total), total: total, problem: problem,
                onnext: { current = total == 0 ? 0 : current % total + 1 },
                onprevious: { current = current > 1 ? current - 1 : total }, onselectall: { event = "Select all" },
                onclose: { event = "Close" }
            )
            .control(control)
            NStack(direction: .row, gap: .sm, align: .center) {
                NButton("Focus Find") { control.focus(.find, select: true) }
                NButton("Focus Replace") { control.focus(.replace, select: false) }
                NText(event, tone: .dim)
            }
            NText("Type ( with Regex on to see the problem state.", tone: .dim)
            NFindBar(
                query: $query, replacement: $replacement, showReplace: $replacing, current: 1, total: 3,
                onreplace: { event = "Replace with \(replacement)" }, onreplaceall: { event = "Replace all" },
                onexclude: { event = "Exclude" }
            )
            .frame(width: 420)
            NFindBar(
                query: .constant("total"), editable: false, counter: "Search wrapped", active: true,
                label: "Find in read-only file")
            NText("Read-only, with a notice in place of the counter.", tone: .dim)
        }
        .frame(width: 640)
    }
}
