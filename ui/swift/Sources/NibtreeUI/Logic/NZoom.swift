import Foundation

/// Image zoom for media previews, the Swift side of ui/web `logic/zoom.ts`: fixed steps for zoom in and out, the zoom
/// that fits an image (or both images of a compare) in its box, the words for a zoom and an image's size, and scroll
/// positions kept in step between two compared images.
public enum NZoom {
    /// What a scroll view shows: the part of its page in view, and the page's size.
    struct Scrolled: Equatable, Sendable {
        let seen: CGRect
        let page: CGSize
    }

    public static let steps: [Double] = [0.1, 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 6, 8]

    /// The next zoom step above (`up`) or below the current zoom, which may sit between steps.
    public static func next(_ current: Double, up: Bool) -> Double {
        if up {
            return steps.first { $0 > current + 0.001 } ?? steps[steps.count - 1]
        }
        return steps.last { $0 < current - 0.001 } ?? steps[0]
    }

    /// The zoom that fits the whole image in the box; small images keep their real size.
    public static func fit(_ natural: CGSize?, box: CGSize) -> Double {
        guard let natural, natural.width > 0, natural.height > 0, box.width > 0, box.height > 0 else {
            return 1
        }
        return min(1, box.width / natural.width, box.height / natural.height)
    }

    /// One zoom for several images, so a compare shows them at the same scale: the smallest fit.
    public static func sharedFit(_ naturals: [CGSize?], box: CGSize) -> Double {
        naturals.compactMap { $0 }.map { fit($0, box: box) }.min() ?? 1
    }

    /// The zoom in percent, like "150%".
    public static func label(_ zoom: Double) -> String {
        "\(Int((zoom * 100).rounded()))%"
    }

    /// An image's head line: its dimensions once known, then the caller's size and type.
    public static func mediaInfo(_ natural: CGSize?, _ info: String) -> String {
        let size = natural.map { "\(Int($0.width.rounded())) x \(Int($0.height.rounded())) px" } ?? ""
        return [size, info].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// Where `to` starts when it is at the same place as `from`, in proportion to how far each can scroll.
    static func syncedScroll(from: Scrolled, to: Scrolled) -> CGPoint {
        let left = share(from.seen.minX, page: from.page.width, view: from.seen.width)
        let top = share(from.seen.minY, page: from.page.height, view: from.seen.height)
        return CGPoint(
            x: (left * max(0, to.page.width - to.seen.width)).rounded(),
            y: (top * max(0, to.page.height - to.seen.height)).rounded())
    }

    private static func share(_ position: CGFloat, page: CGFloat, view: CGFloat) -> CGFloat {
        let range = page - view
        return range > 0 ? min(1, max(0, position / range)) : 0
    }
}
