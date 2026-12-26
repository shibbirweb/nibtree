import NibtreeCode
import SwiftUI

/// Side by side, side by side line for line, or in one column.
public enum NDiffViewLayout: String, CaseIterable, Sendable {
    case split, aligned, inline
}

/// Two versions of a text compared: the Swift side of ui/web `DiffView` (docs/components/DiffView.md), read only. Use
/// it for file diffs, the Changes diff and compare tabs. `split` has each side's line numbers facing the other,
/// `aligned` has a sign on each changed line and a hatched filler where a side has no lines, and `inline` shows the
/// old lines above the ones that replace them. Side by side, both sides scroll as one.
///
/// One canvas draws each pane at rest. The panes become macOS text views, to select and to scroll, once the pointer is
/// over them, a text does not fit or the app has `extensions`. Those get every pane's text view, are read once, and
/// draw the app's own marks, such as folds; inline, the text has the removed lines too, where they are shown. Without
/// a `ratio` binding the frame keeps the split itself.
public struct NDiffView: View {
    private let original: String
    private let modified: String
    private let layout: NDiffViewLayout
    private let language: NCodeLanguage
    private let height: NViewHeight
    private let label: String
    private let sideLabels: NDiffSideLabels?
    private let ratio: Binding<Double>?
    private let oncommitratio: ((Double) -> Void)?
    private let extensions: [NCodeEditorExtension]
    @State private var live = false
    @State private var scroll = NDiffScroll()

    /// `ratio` (0 to 1) is data: the split the user drags.
    public init(
        original: String, modified: String, layout: NDiffViewLayout = .split, language: NCodeLanguage = .plain,
        height: NViewHeight = .fill, label: String, sideLabels: NDiffSideLabels? = nil,
        ratio: Binding<Double>? = nil, oncommitratio: ((Double) -> Void)? = nil,
        extensions: [NCodeEditorExtension] = []
    ) {
        self.original = original
        self.modified = modified
        self.layout = layout
        self.language = language
        self.height = height
        self.label = label
        self.sideLabels = sideLabels
        self.ratio = ratio
        self.oncommitratio = oncommitratio
        self.extensions = extensions
    }

    public var body: some View {
        let panes = NDiffPanes.shared(original, modified, layout: layout, language: language)
        let new = NDiffPaneLook(pane: panes.modified, layout: layout, side: .modified)
        NDiffFrame(
            layout: layout == .inline ? .inline : .split, label: label, sideLabels: sideLabels, ratio: ratio,
            oncommitratio: oncommitratio
        ) {
            if let old = panes.original {
                pane(
                    NDiffPaneLook(pane: old, layout: layout, side: .original), value: original,
                    name: sideLabels?.original ?? "Original")
            }
        } modified: {
            pane(new, value: modified, name: sideLabels?.modified ?? "Modified")
        }
        .divided(to: new.contentSize.height)
        .frame(height: height.points)
        .onHover { inside in
            if inside && !live {
                live = true
            }
        }
        .onAppear {
            if !extensions.isEmpty {
                live = true
            }
        }
        .layoutValue(key: NStackGrows.self, value: height.points == nil)
        .layoutValue(key: NStackShrinks.self, value: height.points == nil)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    private func pane(_ look: NDiffPaneLook, value: String, name: String) -> some View {
        Group {
            if live {
                NDiffPaneMount(look: look, scroll: scroll, label: name, extensions: extensions)
            } else {
                NDiffPaneRoom(look: look, overflow: NOptionListOverflow(scrolls: $live)) {
                    NDiffPaneFace(look: look)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isStaticText)
                .accessibilityLabel(name)
                .accessibilityValue(value)
            }
        }
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }
}
