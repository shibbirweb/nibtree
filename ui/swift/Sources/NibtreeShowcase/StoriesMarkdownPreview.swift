import AppKit
import NibtreeUI
import SwiftUI

/// A source editor and its preview, which scroll together. Typing renders again after a pause, a task box edits its
/// line, and links say what they would open.
struct MarkdownPreviewStory: View {
    private static let readme = """
        # Storefront

        A small shop on **Svelte** and `Rust`. See the [guide](https://example.com) or [the end](#the-end).

        ## Tasks

        - [x] Cart
        - [ ] Checkout

        | Branch | State |
        | --- | --- |
        | main | clean |
        | feat/cart | 2 ahead |

        ```ts
        export const total = (items: number[]) => items.reduce((sum, item) => sum + item, 0);
        ```

        ![A chart](chart.png) and ![a badge](https://example.com/badge.svg)

        ## Setup

        Install it, then open the folder. The page opens on its own, and stays open while you work.

        1. Pick a branch
        2. Commit
        3. Push

        ## The end

        The link at the top scrolls here.
        """

    private struct NoFiles: LocalizedError {
        var errorDescription: String? { "No files in the showcase" }
    }

    @State private var editor = StoryEditor(MarkdownPreviewStory.readme)
    @State private var preview = NMarkdownPreviewControl()
    @State private var docVersion = 0
    @State private var syncs = true
    @State private var highlights = true
    @State private var said = "Click a task box or a link"
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NStack(gap: .sm) {
            NStack(direction: .row, gap: .sm, align: .center) {
                NSwitch(checked: $syncs, label: "Scroll together")
                NText("Scroll together")
                NSwitch(checked: $highlights, label: "Highlight code")
                NText("Highlight code")
                NButton("Line 10") { preview.scroll(toLine: 9) }
                NText(said, tone: .dim)
            }
            NGrid(columns: .two) {
                NCard(label: "Source") {
                    StoryEditorView(editor: editor) { docVersion += 1 }.frame(height: 320)
                }
                NCard(label: "Preview") {
                    NMarkdownPreview(
                        label: "README.md", docVersion: docVersion, getSource: { editor.text }, view: editor,
                        visible: true, syncScroll: syncs, initialLine: 0, highlighting: highlights,
                        loadParser: { NCodeParser.known($0) },
                        linkContext: {
                            NLinkContext(documentPath: "/demo/README.md", rootPath: "/demo") {
                                $0.hasPrefix("/demo/")
                            }
                        }, loadImage: { _ in throw NoFiles() }, isDark: { scheme == .dark },
                        onlink: { said = Self.words($0) }, ontoggletask: { toggle($0) }
                    )
                    .control(preview)
                    .frame(height: 320)
                }
            }
        }
        .frame(width: 860)
    }

    private static func words(_ target: NLinkTarget) -> String {
        switch target {
        case .external(let url): "Open \(url)"
        case .file(let filePath, _): "Open \(filePath)"
        case .anchor, .blocked: "Nothing to open"
        }
    }

    private func toggle(_ line: Int) {
        var lines = editor.text.components(separatedBy: "\n")
        let isDone = lines[line].contains("[x]")
        lines[line] = lines[line].replacingOccurrences(of: isDone ? "[x]" : "[ ]", with: isDone ? "[ ]" : "[x]")
        editor.text = lines.joined(separator: "\n")
        docVersion += 1
        said = "Toggled line \(line + 1)"
    }
}

/// A plain text view as the source editor. Its lines do not wrap, so all are as tall.
@MainActor
private final class StoryEditor: NMarkdownSourceView {
    let scroller = NSTextView.scrollableTextView()
    var onscroll: (@MainActor () -> Void)?

    init(_ text: String) {
        scroller.drawsBackground = false
        view?.drawsBackground = false
        view?.isRichText = false
        view?.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        view?.textContainer?.widthTracksTextView = false
        view?.textContainer?.size = CGSize(
            width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view?.string = text
    }

    private var view: NSTextView? { scroller.documentView as? NSTextView }

    var text: String {
        get { view?.string ?? "" }
        set { view?.string = newValue }
    }

    private var lineHeight: CGFloat {
        let lines = text.components(separatedBy: "\n").count
        return max(1, (view?.frame.height ?? 0) / CGFloat(max(1, lines)))
    }

    private var most: CGFloat { (view?.frame.height ?? 0) - scroller.contentView.bounds.height }

    var topLine: Double { Double(max(0, scroller.contentView.bounds.minY) / lineHeight) }

    var isAtEnd: Bool { most > 0 && scroller.contentView.bounds.minY >= most - 1 }

    func scroll(toLine line: Double) {
        scroll(to: CGFloat(line) * lineHeight)
    }

    func scrollToEnd() {
        scroll(to: most)
    }

    private func scroll(to top: CGFloat) {
        scroller.contentView.scroll(to: CGPoint(x: 0, y: max(0, min(top, most))))
        scroller.reflectScrolledClipView(scroller.contentView)
    }
}

private struct StoryEditorView: NSViewRepresentable {
    let editor: StoryEditor
    let onedit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let clip = editor.scroller.contentView
        clip.postsBoundsChangedNotifications = true
        context.coordinator.editor = editor
        NotificationCenter.default.addObserver(
            context.coordinator, selector: #selector(Coordinator.scrolled),
            name: NSView.boundsDidChangeNotification, object: clip)
        (editor.scroller.documentView as? NSTextView)?.delegate = context.coordinator
        return editor.scroller
    }

    func updateNSView(_ view: NSScrollView, context: Context) {
        context.coordinator.onedit = onedit
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        weak var editor: StoryEditor?
        var onedit: (() -> Void)?

        @objc func scrolled() {
            editor?.onscroll?()
        }

        func textDidChange(_ notification: Notification) {
            onedit?()
        }
    }
}
