import NibtreeTokens
import SwiftUI

/// What `markdown-rich.css` adds to `markdown.css`, and the sizes of the rich editor's own marks.
enum NMarkdownEditorLook {
    /// `ul[data-type="taskList"]`'s `padding-left`, which holds the boxes.
    static func taskIndent(_ size: CGFloat) -> CGFloat { 1.4 * size }

    static func listIndent(_ size: CGFloat) -> CGFloat { 2 * size }

    /// `li + li`.
    static func itemGap(_ size: CGFloat) -> CGFloat { 0.25 * size }

    /// Under a paragraph, a list, a table, code and a quote.
    static let blockGap: CGFloat = 16
    /// `.md-body pre`.
    static let codePadding = EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
    /// Over a diagram, under its code.
    static let diagramGap = GMSpace.s4
    /// `.md-body :is(th, td)`.
    static let cellPadding = CGSize(width: 13, height: 6)
    /// `img.md-image-blocked`'s least size.
    static let blocked = CGSize(width: 48, height: 24)
    /// `.ProseMirror-selectednode`'s outline.
    static let outline: CGFloat = 2
    /// How far code scrolls past the caret, so the letters after it are in view.
    static let codeMargin: CGFloat = 24

    /// The language of a block of code, which stands a little over the line it is on.
    struct Language {
        let font: NTypography.FontKey
        let baseline: CGFloat
        let rise: CGFloat
    }

    @MainActor static let language: Language = {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.xsmall)
        return Language(
            font: font, baseline: NTextMetrics.lineBox(font, lineHeight: GMLineHeight.dense).baseline, rise: 4)
    }()
}
