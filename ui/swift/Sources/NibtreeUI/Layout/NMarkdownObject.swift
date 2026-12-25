import SwiftUI

/// Something in a line that is not words.
enum NMarkdownObject {
    case picture(NMarkdownPicture)
    /// A task's box, with its source line. A document pulls it into the list's indent.
    case task(line: Int, isDone: Bool, isDocument: Bool)
    /// The triangle of a `<details>`.
    case fold(id: Int, isOpen: Bool)
    /// Why a preview does not show an image.
    case note(String)
    /// The room of an image a preview has not loaded yet: `img:not([src])`.
    case waiting(file: String?, width: CGFloat?, height: CGFloat?)
    /// An image the rich editor does not show: `img.md-image-blocked`, an empty dashed box.
    case blocked
}

/// An image that could be read, and the size its tag gives it.
struct NMarkdownPicture {
    let image: NCanvasImage
    let width: CGFloat?
    let height: CGFloat?
    /// `max-width: 100%` and `vertical-align: middle`, a document's own styles.
    let isFluid: Bool

    func size(room: CGFloat?) -> CGSize {
        let natural = image.natural ?? .zero
        let ratio = natural.height > 0 ? natural.width / natural.height : 1
        var wide = width ?? height.map { $0 * ratio } ?? natural.width
        if isFluid, let room {
            wide = min(wide, room)
        }
        return CGSize(width: wide, height: height ?? (ratio > 0 ? wide / ratio : 0))
    }
}

/// An object's room in its line: its size, its margins, and where it stands on the baseline.
struct NMarkdownObjectBox {
    /// WebKit's checkbox is 12 points square, in an 11 point font its margins are measured in.
    private static let controlFont: CGFloat = 11
    /// The least an image without a picture takes.
    private static let least: CGFloat = 24

    let size: CGSize
    var left: CGFloat = 0
    var right: CGFloat = 0
    /// From the baseline up to the top of its margins, and down to their bottom.
    let above: CGFloat
    let below: CGFloat
    /// From the top of its margins to its own top.
    var top: CGFloat = 0

    var advance: CGFloat { left + size.width + right }

    @MainActor
    init(_ object: NMarkdownObject, face: NMarkdownFace, room: CGFloat?) {
        var bottom: CGFloat = 0
        var isMiddle = false
        var baseline: CGFloat?
        switch object {
        case .picture(let picture):
            size = picture.size(room: room)
            isMiddle = picture.isFluid
        case .task(_, _, let isDocument):
            size = CGSize(width: NCheckboxBox.side, height: NCheckboxBox.side)
            // Release notes keep the browser's own margins.
            isMiddle = isDocument
            (left, right) = isMiddle ? (-1.4 * Self.controlFont, 0.35 * Self.controlFont) : (2, 2)
            (top, bottom) = isMiddle ? (0, 0.2 * Self.controlFont) : (3, 3)
        case .fold:
            size = CGSize(width: 0.66 * face.size, height: 0.66 * face.size)
            right = 0.4 * face.size
        case .note(let text):
            let note = NMarkdownNote(text, face: face)
            size = note.size(room: room)
            baseline = note.baseline(room: room)
        case .waiting(_, let width, let height):
            size = CGSize(width: max(Self.least, width ?? 0), height: max(Self.least, height ?? 0))
            isMiddle = true
        case .blocked:
            size = NMarkdownEditorLook.blocked
            isMiddle = true
        }
        let height = top + size.height + bottom
        let xHeight = isMiddle ? NMarkdownMetrics.of(face).xHeight : 0
        above = baseline ?? (isMiddle ? height / 2 + xHeight / 2 : height)
        below = height - above
    }
}
