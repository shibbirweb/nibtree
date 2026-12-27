import AppKit
import NibtreeCode
import NibtreeTokens

/// The text of a live diff pane: macOS selects, copies and scrolls it. The colors behind the changed lines come from
/// the look, like at rest.
final class NDiffPaneText: NSTextView {
    /// A text view made with a container does not hold its text.
    private let storage = NSTextStorage()
    private let setter: NDiffPaneSetter
    private(set) var look: NDiffPaneLook
    private(set) var palette: Palette

    init(look: NDiffPaneLook, palette: Palette) {
        self.look = look
        self.palette = palette
        setter = NDiffPaneSetter(line: look.line)
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: NCodeEditorText.endless)
        storage.addLayoutManager(manager)
        manager.addTextContainer(container)
        manager.allowsNonContiguousLayout = true
        manager.delegate = setter
        container.lineFragmentPadding = 0
        super.init(frame: .zero, textContainer: container)
        isEditable = false
        isSelectable = true
        isRichText = false
        usesFontPanel = false
        usesRuler = false
        focusRingType = .none
        drawsBackground = true
        // The pane sets its size, as the rows are known.
        isVerticallyResizable = false
        isHorizontallyResizable = false
        load()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var textContainerOrigin: NSPoint {
        CGPoint(x: NDiffPaneLook.codeLeft, y: NDiffPaneLook.paddingY)
    }

    /// Another text starts without a selection; new colors for the same one keep it.
    func show(_ look: NDiffPaneLook, palette: Palette) {
        let isSame = look.pane === self.look.pane
        let isRecolored = palette != self.palette
        self.look = look
        self.palette = palette
        setter.line = look.line
        if isSame && !isRecolored {
            return
        }
        let selection = isSame ? selectedRange() : NSRange(location: 0, length: 0)
        load()
        setSelectedRange(selection)
    }

    // MARK: The text

    private func load() {
        backgroundColor = Self.shade(palette, .editorBg)
        selectedTextAttributes = [.backgroundColor: Self.shade(palette, .editorSelection)]
        let built = NSMutableAttributedString()
        var above: [Int: CGFloat] = [:]
        var waiting = 0
        var isFirst = true
        for row in look.pane.rows {
            if row.kind == .filler {
                waiting += 1
                continue
            }
            if !isFirst {
                built.append(NSAttributedString(string: "\n", attributes: attributes(.plain)))
            }
            isFirst = false
            if waiting > 0 {
                above[built.length] = CGFloat(waiting) * look.line.height
                waiting = 0
            }
            append(row, to: built)
        }
        setter.above = above
        storage.setAttributedString(built)
        needsDisplay = true
    }

    /// A row's line with its own tabs, which its colors were worked out without.
    private func append(_ row: NDiffRow, to built: NSMutableAttributedString) {
        let text = look.pane.texts[row.text]
        let line = text.range(row.line)
        let columns = text.columns(row.line)
        var (index, shown) = (0, 0)
        for run in look.pane.pages[row.text].rows[row.line] {
            shown += run.text.utf16.count
            let start = index
            while index < line.count, columns?[index + 1] ?? index + 1 <= shown {
                index += 1
            }
            if start < index {
                let part = text.string((line.lowerBound + start)..<(line.lowerBound + index))
                built.append(NSAttributedString(string: part, attributes: attributes(run.ink)))
            }
        }
    }

    private func attributes(_ ink: NCodeInk) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NCodePage.font(ink), .foregroundColor: Self.shade(palette, ink.tone.color),
            .paragraphStyle: NCodeEditorStore.paragraph(tabSize: NCodePage.tabSize),
        ]
        if ink.underline {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        return attributes
    }

    private static func shade(_ palette: Palette, _ color: GMColorToken) -> NSColor {
        NSColor(cgColor: palette.cgColor(color)) ?? .textColor
    }

    // MARK: Drawing

    /// Without font smoothing, like the resting canvas and the web.
    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.cgContext.setShouldSmoothFonts(false)
        super.draw(dirtyRect)
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        cg.saveGState()
        cg.clip(to: rect)
        look.drawBacks(
            look.rows(from: rect.minY, to: rect.maxY), left: 0, width: bounds.width, top: 0, palette: palette,
            scale: max(1, window?.backingScaleFactor ?? 2), in: cg)
        cg.restoreGState()
    }
}

/// Puts the rows of a live pane where the resting one draws them, with the room of the fillers above them.
final class NDiffPaneSetter: NSObject, NSLayoutManagerDelegate {
    /// The room above a line, by its first character.
    var above: [Int: CGFloat] = [:]
    var line: NLineBox

    init(line: NLineBox) {
        self.line = line
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
        lineFragmentUsedRect: UnsafeMutablePointer<NSRect>, baselineOffset: UnsafeMutablePointer<CGFloat>,
        in textContainer: NSTextContainer, forGlyphRange glyphRange: NSRange
    ) -> Bool {
        let room = above[layoutManager.characterIndexForGlyph(at: glyphRange.location)] ?? 0
        lineFragmentRect.pointee.size.height = room + line.height
        lineFragmentUsedRect.pointee.size.height = room + line.height
        let start = NDiffPaneLook.paddingY + lineFragmentRect.pointee.minY
        // Half points, for the 2x screens Macs have; on a 1x screen AppKit rounds the rest.
        baselineOffset.pointee = ((start + room + line.baseline) * 2).rounded() / 2 - start
        return true
    }
}
