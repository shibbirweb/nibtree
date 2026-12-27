import AppKit
import NibtreeUI
import SwiftUI

/// An editor with its language and its wrapping, one that is only read, one an app adds something to, and two
/// editors of one document, each with its own caret.
struct CodeEditorStory: View {
    private static let source = """
        import { greet } from "./greet";

        // Say hello to everyone on the list.
        export function welcome(names: string[]): string[] {
          return names.map((name) => greet(name));
        }

        """
    private static let settings = """
        {
          "theme": "gm-dark",
          "fontSize": 13,
          "wrap": false
        }
        """

    @State private var value = CodeEditorStory.source
    @State private var language = NCodeLanguage.ts
    @State private var wrap = false
    @State private var notes = "Type here, then look at the count."
    @State private var edits = 0
    @State private var panes = CodeEditorStory.twoPanes()
    @State private var long = CodeEditorStory.longPane()

    private static func twoPanes() -> [NCodePane] {
        let document = NCodeDocument("One text in two editors\n")
        return [NCodePane(of: document), NCodePane(of: document)]
    }

    /// A longer text with all that helps in one: fold arrows, pinned lines, the minimap and marks.
    private static func longPane() -> NCodePane {
        let body = (1...60).map { "    log(\($0));\n" }.joined()
        let pane = NCodePane(of: NCodeDocument("class Long {\n  run() {\n\(body)  }\n}\n"))
        var marks = NCodeMarks()
        (marks.hasFoldArrows, marks.hasStickyScroll, marks.hasMinimap, marks.hasMarkStrip) = (true, true, true, true)
        pane.marks = marks
        pane.lineMarks = [
            NCodeLineMark(3..<5, .added), NCodeLineMark(12..<20, .modified), NCodeLineMark(30..<30, .deleted),
            NCodeLineMark(40..<43, .conflict), NCodeLineMark(50..<51, .find),
        ]
        pane.show(top: 20)
        return pane
    }

    var body: some View {
        NStack(gap: .md) {
            NStack(direction: .row, gap: .lg, align: .center) {
                NSegmented(
                    options: [
                        NSegmentedOption(value: NCodeLanguage.ts, label: "TypeScript"),
                        NSegmentedOption(value: NCodeLanguage.plain, label: "Plain"),
                    ], value: $language, label: "Language")
                NStack(direction: .row, gap: .xs, align: .center) {
                    NSwitch(checked: $wrap, label: "Wrap")
                    NText("Wrap")
                }
                NText("\(value.split(separator: "\n", omittingEmptySubsequences: false).count) lines", tone: .dim)
                NButton("Reset") { value = Self.source }
            }
            NCodeEditor(value: $value, language: language, wrap: wrap, height: .medium, label: "welcome.ts")
            NCodeEditor(
                value: .constant(Self.settings), language: .json, readOnly: true, height: .small,
                label: "settings.json")
            NText("\(edits) edits", tone: .dim)
            NCodeEditor(
                value: $notes, lineNumbers: false, height: .xsmall, label: "Notes",
                extensions: [
                    NCodeEditorExtension { text in
                        text.toolTip = "Added by an extension"
                        return { text.toolTip = nil }
                    },
                ], onchange: { _ in edits += 1 })
            NStack(direction: .row, gap: .md) {
                ForEach(panes.indices, id: \.self) { index in
                    NCodeEditor(pane: panes[index], label: "Pane \(index + 1)")
                        .frame(height: 80)
                }
            }
            NCodeEditor(pane: long, language: .ts, label: "long.ts")
                .frame(height: 200)
        }
    }
}
