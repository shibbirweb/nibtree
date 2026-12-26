import AppKit

/// Puts a live editor's rows where WebKit has them: each as high as the web's line box, its baseline on a whole device
/// pixel, and breaking where `NCodeWrap` does.
final class NCodeEditorSetter: NSObject, NSLayoutManagerDelegate {
    private let line: NLineBox
    /// The room above the first row.
    private let top: CGFloat

    init(line: NLineBox, top: CGFloat) {
        self.line = line
        self.top = top
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
        lineFragmentUsedRect: UnsafeMutablePointer<NSRect>, baselineOffset: UnsafeMutablePointer<CGFloat>,
        in textContainer: NSTextContainer, forGlyphRange glyphRange: NSRange
    ) -> Bool {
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
