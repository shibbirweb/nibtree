import AppKit
import CoreText
import NibtreeTokens
import SwiftUI

/// The field's box and, until the text field takes over, its first look: the name selected.
struct NRenameFieldLook: Sendable {
    /// The CSS `1px solid` border.
    nonisolated static let border = 1.0
    /// The text's left edge in the box.
    nonisolated static let inset = border + GMRenameFieldTokens.paddingX

    /// Whose sizes and background the field takes: `RenameField`'s, or a tree row's.
    enum Style: Sendable {
        case field, treeRow
    }

    let invalid: Bool
    let style: Style
    /// How much of the name is selected, in UTF-16 units; nil for all of it.
    let selected: Int?
    let spec: NTextSpec
    var font: NTypography.FontKey { spec.font }

    @MainActor
    init(value: String, invalid: Bool, style: Style = .field, selected: Int? = nil) {
        let font = NTypography.FontKey(GMTextStyles.body)
        spec = NTextSpec(
            text: value, font: font, kerning: 0, tabular: false, truncate: false,
            line: NTextMetrics.lineBox(font, lineHeight: nil), tone: .text, strike: false)
        self.invalid = invalid
        self.style = style
        self.selected = selected.flatMap { $0 < (value as NSString).length ? $0 : nil }
    }

    /// TreeRow.svelte's `calc(var(--tree-row-height) - var(--space-2))` in a tree row.
    var height: CGFloat {
        style == .treeRow ? GMTreeTokens.rowHeight - GMSpace.s2 : GMRenameFieldTokens.height
    }

    /// The width with nothing on offer: WebKit's 20 characters plus padding and border.
    @MainActor
    var naturalWidth: CGFloat {
        NInputLook.fieldWidth(font) + 2 * Self.inset
    }

    /// The selection's height: the font's ascent and descent together, rounded (WebKit), centered in the line.
    @MainActor
    var selectionHeight: CGFloat {
        let appKit = NTypography.nsFont(font)
        return (appKit.ascender - appKit.descender).rounded()
    }

    @MainActor
    func draw(size: CGSize, palette: Palette, scale: CGFloat, text: Bool, dark: Bool, in cg: CGContext) {
        let radius = style == .treeRow ? GMRadius.small : GMRenameFieldTokens.radius
        let box = CGRect(origin: .zero, size: size)
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(style == .treeRow ? .panel : .editorBg))
        cg.fillPath()
        cg.addPath(outer)
        cg.addPath(
            CGPath(
                roundedRect: box.insetBy(dx: Self.border, dy: Self.border), cornerWidth: radius - Self.border,
                cornerHeight: radius - Self.border, transform: nil))
        cg.setFillColor(palette.cgColor(invalid ? .danger : .accent))
        cg.fillPath(using: .evenOdd)
        guard text, !spec.text.isEmpty else {
            return
        }
        let origin = spec.state.origin
        let layout = spec.state.layout ?? spec.layout(width: nil)
        let room = max(0, size.width - 2 * Self.inset)
        // The text box clips what does not fit, as a text field scrolls its text.
        cg.clip(to: CGRect(x: Self.inset, y: 0, width: room, height: size.height))
        cg.translateBy(
            x: origin.x - (origin.x * scale).rounded() / scale + Self.inset,
            y: origin.y - (origin.y * scale).rounded() / scale + (size.height - spec.line.height) / 2)
        let high = selectionHeight
        cg.setFillColor(NWebKitColors.selection(dark: dark))
        let chosen = selectedWidth(layout)
        cg.fill(CGRect(x: 0, y: (spec.line.height - high) / 2, width: chosen, height: high))
        let color = NWebKitColors.selectedText(dark: dark) ?? palette.cgColor(.text)
        guard selected != nil else {
            NTextEngine.draw(layout, line: spec.line, color: color, strike: nil, scale: scale, in: cg)
            return
        }
        // The selected part in the selection's text color, the rest in the field's.
        let rest = max(room, layout.width) - chosen
        let parts: [(CGFloat, CGFloat, CGColor)] = [(0, chosen, color), (chosen, rest, palette.cgColor(.text))]
        for (left, width, color) in parts {
            cg.saveGState()
            cg.clip(to: CGRect(x: left, y: 0, width: width, height: spec.line.height))
            NTextEngine.draw(layout, line: spec.line, color: color, strike: nil, scale: scale, in: cg)
            cg.restoreGState()
        }
    }

    /// How wide the selected part of the laid out name is.
    private func selectedWidth(_ layout: NTextEngine.Layout) -> CGFloat {
        guard let selected, let line = layout.lines.first else {
            return layout.width
        }
        return CTLineGetOffsetForStringIndex(line, selected, nil)
    }
}

/// The field's size: the token height, and the width on offer (a row's share) or WebKit's own; SwiftUI's text field
/// sits in the text's place.
struct NRenameFieldFrame: Layout {
    let look: NRenameFieldLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let width = offer ?? MainActor.assumeIsolated { look.naturalWidth }
        return CGSize(width: width, height: look.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.spec.state.origin = bounds.origin
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        let inset = NRenameFieldLook.inset
        subviews.dropFirst().first?.place(
            at: CGPoint(x: bounds.minX + inset, y: bounds.midY), anchor: .leading,
            proposal: ProposedViewSize(width: max(0, bounds.width - 2 * inset), height: nil))
    }
}

/// Selects the first `length` UTF-16 units of the field in front of it once that field has the keyboard: AppKit
/// selects a field's whole text when it takes the focus, and SwiftUI has no selection of its own before macOS 15.
struct NRenameSelection: NSViewRepresentable {
    let name: String
    let length: Int

    func makeNSView(context: Context) -> NRenameSelectionView {
        let view = NRenameSelectionView(frame: .zero)
        view.name = name
        view.length = length
        return view
    }

    func updateNSView(_ view: NRenameSelectionView, context: Context) {}
}

/// Waits in the field's window for its editor. It draws nothing and takes no clicks.
final class NRenameSelectionView: NSView {
    /// A frame between looks for the editor, for a third of a second at most.
    private static let wait = 1.0 / 60
    private static let looks = 20

    var name = ""
    var length = 0

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        select(looks: Self.looks)
    }

    private func select(looks: Int) {
        guard looks > 0, let window else {
            return
        }
        // Once the name was typed over, the selection is the user's.
        if let editor = window.firstResponder as? NSTextView, editor.isFieldEditor, editor.string == name {
            editor.setSelectedRange(NSRange(location: 0, length: length))
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.wait) { [weak self] in
            MainActor.assumeIsolated { self?.select(looks: looks - 1) }
        }
    }
}
