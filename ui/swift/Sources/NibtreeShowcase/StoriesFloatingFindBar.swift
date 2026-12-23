import NibtreeUI
import SwiftUI

/// A bar over a terminal's text, and one in a pane too narrow for its whole field.
struct FloatingFindBarStory: View {
    private static let text = "$ bun run build\nbuild error: missing tax.ts\nerror: 1 file failed"
    @State private var query = "error"
    @State private var options = NSearchOptions()
    @State private var current = 1
    @State private var open = true
    @State private var event = "Nothing yet"
    @State private var control = NFindBarControl()

    private var total: Int {
        query.isEmpty ? 0 : Self.text.components(separatedBy: query).count - 1
    }

    private var counter: String {
        if query.isEmpty {
            return ""
        }
        return total == 0 ? "No results" : "\(min(current, total)) of \(total)"
    }

    var body: some View {
        let total = total
        NStack(gap: .sm) {
            pane {
                if open {
                    NFloatingFindBar(
                        query: $query, options: $options, counter: counter, problem: !query.isEmpty && total == 0,
                        label: "Find in terminal",
                        onsearch: { text, _ in event = "Search \(text)" },
                        onnext: { current = total == 0 ? 0 : current % total + 1 },
                        onprevious: { current = current > 1 ? current - 1 : total }, onclose: { open = false }
                    )
                    .control(control)
                }
            }
            NStack(direction: .row, gap: .sm, align: .center) {
                NButton("Find") {
                    open = true
                    control.focus(.find, select: true)
                }
                NText(event, tone: .dim)
            }
            pane {
                NFloatingFindBar(query: .constant("error"), counter: "2 of 5")
            }
            .frame(width: 320)
        }
        .frame(width: 640)
    }

    private func pane(@ViewBuilder bar: () -> some View) -> some View {
        NCodeBlock(text: Self.text, label: "Terminal")
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
            .overlay(content: bar)
    }
}
