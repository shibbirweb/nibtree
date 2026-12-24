import NibtreeTokens
import SwiftUI

/// Everything a diff's pane draws, worked out as DiffView.svelte's editor extensions do (`editor/theme.ts`,
/// `diffColors.ts`, `mergeGutterTheme.ts` and `alignedGutters.ts`). The resting canvas and the live pane both draw with
/// it. `NDiffPanePaint.swift` has the drawing.
@MainActor
struct NDiffPaneLook {
    enum Side: Sendable {
        case original, modified
    }

    /// CodeMirror's bar beside an inline diff's changes: a column of 3 points, the first one empty.
    nonisolated static let barColumn: CGFloat = 3
    nonisolated static let barLeft: CGFloat = 1
    nonisolated static let paddingY = NCodeEditorLook.paddingY
    nonisolated static let codeLeft = NCodeEditorLook.codeLeft
    nonisolated static let codeRight = NCodeEditorLook.codeRight

    let pane: NDiffPane
    let layout: NDiffViewLayout
    let side: Side
    let line = NCodeEditorLook.line
    /// The line numbers' column.
    let numbers: CGFloat
    /// The line numbers with the signs (aligned) or the bar (inline) after them.
    let gutter: CGFloat
    let state = NDiffPaneState()

    init(pane: NDiffPane, layout: NDiffViewLayout, side: Side) {
        self.pane = pane
        self.layout = layout
        self.side = side
        numbers = NCodeEditorLook.gutter(lines: pane.lineCount)
        switch layout {
        case .split: gutter = numbers
        case .aligned: gutter = numbers + GMDiffFrameTokens.signWidth
        case .inline: gutter = numbers + Self.barColumn
        }
    }

    /// Side by side, each side's numbers face the other: the old side has them on its right.
    var isGutterLast: Bool { layout == .split && side == .original }

    /// Its text with the padding, without the gutter.
    var codeWidth: CGFloat { Self.codeLeft + pane.width + Self.codeRight }

    var contentSize: CGSize {
        CGSize(width: gutter + codeWidth, height: CGFloat(pane.rows.count) * line.height + 2 * Self.paddingY)
    }

    func overflows(_ size: CGSize) -> Bool {
        contentSize.width > size.width + 0.01 || contentSize.height > size.height + 0.01
    }

    /// The top of a row, from the top of the content.
    func top(_ row: Int) -> CGFloat { Self.paddingY + CGFloat(row) * line.height }

    /// The rows between two heights of the content.
    func rows(from top: CGFloat, to bottom: CGFloat) -> Range<Int> {
        let first = Int(((top - Self.paddingY) / line.height).rounded(.down))
        let last = Int(((bottom - Self.paddingY) / line.height).rounded(.up))
        let start = min(max(0, first), pane.rows.count)
        return start..<max(start, min(last, pane.rows.count))
    }

    // MARK: Colors

    /// A changed line, and the changed words on it.
    var lineColor: GMColorToken {
        switch (layout, side) {
        case (.aligned, .original): .diffRemoved
        case (.aligned, .modified): .diffAdded
        default: .diffModified
        }
    }

    var wordColor: GMColorToken {
        switch (layout, side) {
        case (.aligned, .original): .diffRemovedWord
        case (.aligned, .modified): .diffAddedWord
        default: .diffInline
        }
    }

    /// Behind a changed line's number: by side when aligned, by kind side by side, nothing inline.
    func numberColor(_ row: NDiffRow) -> GMColorToken? {
        guard row.kind == .changed else {
            return nil
        }
        switch layout {
        case .inline: return nil
        case .aligned: return lineColor
        case .split:
            switch row.chunk {
            case .modified: return .diffModified
            case .added: return .diffAdded
            case .deleted: return .diffDeleted
            case .conflict: return .diffConflict
            }
        }
    }

    /// The line across the numbers where only the other side has lines; aligned, the filler shows it already.
    func gapColor(_ row: NDiffRow) -> GMColorToken? {
        guard layout == .split, let gap = row.gap else {
            return nil
        }
        switch gap {
        case .modified: return .diffModifiedEdge
        case .added: return .diffAddedEdge
        case .deleted: return .diffDeletedEdge
        case .conflict: return .diffConflictEdge
        }
    }

    /// The bar beside an inline diff's row. CodeMirror's own red for removed lines is no token; this is the nearest.
    func barColor(_ row: NDiffRow) -> GMColorToken? {
        switch (layout, row.kind) {
        case (.inline, .changed): .diffModifiedEdge
        case (.inline, .removed): .danger
        default: nil
        }
    }

    /// The sign beside an aligned diff's changed lines.
    func sign(_ row: NDiffRow) -> (text: String, color: GMColorToken)? {
        guard layout == .aligned, row.kind == .changed else {
            return nil
        }
        if side == .original {
            return (text: "\u{2212}", color: .danger)
        }
        return (text: "+", color: .diffAddedEdge)
    }
}

/// Where a resting pane was placed, fractions kept.
@MainActor
final class NDiffPaneState {
    var frame = CGRect.zero
}
