import AppKit
import NibtreeUI
import SwiftUI

/// An editor with its language and its wrapping, one that is only read, one an app adds something to, and two documents
/// that take turns in one editor and keep their carets and undo.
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
    @State private var documents = [NCodeDocument("The first text\n"), NCodeDocument("The second text\n")]
    @State private var shown = "0"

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
            NSegmented(
                options: [
                    NSegmentedOption(value: "0", label: "First"), NSegmentedOption(value: "1", label: "Second"),
                ], value: $shown, label: "Document")
            NCodeEditor(document: documents[shown == "0" ? 0 : 1], label: "Document")
                .frame(height: 80)
        }
    }
}
