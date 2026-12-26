import AppKit

/// How the layout manager is used. Only the probe of the tests changes it, until one way is left.
enum NCodeLayoutWay: String, CaseIterable, Sendable {
    /// All of the text is laid out (part 18), or only what is asked for (part 17).
    case whole, gaps
    /// Every row of a text that does not wrap is put where its number says, with gaps in the layout or without.
    case placed, placedWhole
    /// To find the cause: the whole text, without the heights this file sets, or in a container without an end.
    case bare, free

    var isPlaced: Bool { self == .placed || self == .placedWhole }
    var hasGaps: Bool { self == .gaps || self == .placed }
}

/// Puts a live editor's rows where WebKit has them: each as high as the web's line box, its baseline on a whole device
/// pixel, and breaking where `NCodeWrap` does.
final class NCodeEditorSetter: NSObject, NSLayoutManagerDelegate {
    private let line: NLineBox
    /// The room above the first row.
    private let top: CGFloat
    private let way: NCodeLayoutWay
    private let store: NCodeEditorStore
    var isWrapped = false

    init(line: NLineBox, top: CGFloat, way: NCodeLayoutWay, store: NCodeEditorStore) {
        self.line = line
        self.top = top
        self.way = way
        self.store = store
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
        lineFragmentUsedRect: UnsafeMutablePointer<NSRect>, baselineOffset: UnsafeMutablePointer<CGFloat>,
        in textContainer: NSTextContainer, forGlyphRange glyphRange: NSRange
    ) -> Bool {
        if way == .bare {
            return false
        }
        if way.isPlaced, !isWrapped {
            // Where the row is by its number, which is also where the editor says that it is.
            let place = layoutManager.characterIndexForGlyph(at: glyphRange.location)
            let store = store
            let number = MainActor.assumeIsolated { store.line(at: place) }
            let shift = CGFloat(number) * line.height - lineFragmentRect.pointee.minY
            lineFragmentRect.pointee.origin.y += shift
            lineFragmentUsedRect.pointee.origin.y += shift
        }
        lineFragmentRect.pointee.size.height = line.height
        lineFragmentUsedRect.pointee.size.height = line.height
        let start = top + lineFragmentRect.pointee.minY
        // Half points, for the 2x screens Macs have; on a 1x screen AppKit rounds the rest.
        baselineOffset.pointee = ((start + line.baseline) * 2).rounded() / 2 - start
        return true
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldBreakLineByWordBeforeCharacterAt charIndex: Int
    ) -> Bool {
        guard charIndex > 0, let text = layoutManager.textStorage?.mutableString, charIndex < text.length else {
            return true
        }
        let start = max(0, charIndex - 2)
        let units = (start...charIndex).map { text.character(at: $0) }
        return NCodeWrap.breaks(units, before: charIndex - start)
    }
}
