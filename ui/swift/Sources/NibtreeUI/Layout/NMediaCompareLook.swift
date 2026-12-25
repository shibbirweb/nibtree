import NibtreeTokens
import SwiftUI

/// A media compare's sizes and drawing, from MediaCompare.svelte's rules: a bar over two columns, each with a head
/// over its file or message.
struct NMediaCompareLook: Sendable {
    /// The CSS `1px solid` lines: under the bar and the heads, and before the second side.
    nonisolated static let line: CGFloat = 1
    nonisolated static let messagePadding = GMSpace.s11

    struct Side: Sendable {
        let label: NTextSpec
        let info: NTextSpec?
        /// The words in the file's place; nil for a side with a file.
        let message: NTextSpec?
        let isImage: Bool
        let natural: CGSize?
    }

    let sides: [Side]
    /// The zoom controls show, for a side that is an image.
    let hasBar: Bool
    /// Both sides have an image to fit. A single one is not fitted, as on the web, where the other side has no box.
    let fitsBoth: Bool
    let placed = NMediaComparePlaced()

    @MainActor
    init(sides: [NCompareSide], naturals: [CGSize?]) {
        self.sides = zip(sides, naturals).map { side, natural in
            let info = NZoom.mediaInfo(natural, side.info)
            return Side(
                label: Self.spec(side.label, size: GMFontSize.compact, truncate: true),
                info: info.isEmpty ? nil : Self.spec(info, size: GMFontSize.compact, tabular: true),
                message: side.hasFile ? nil : Self.spec(side.message, size: GMFontSize.small),
                isImage: side.hasImage, natural: natural)
        }
        hasBar = sides.contains { $0.kind == .image }
        fitsBoth = sides.allSatisfy(\.hasImage)
    }

    @MainActor
    private static func spec(
        _ text: String, size: CGFloat, tabular: Bool = false, truncate: Bool = false
    ) -> NTextSpec {
        let font = NTypography.FontKey(GMTextStyles.body, size: size)
        return NTextSpec(
            text: text, font: font, kerning: 0, tabular: tabular, truncate: truncate,
            line: NTextMetrics.lineBox(font, lineHeight: nil), tone: .textDim, strike: false)
    }

    var hasNatural: Bool { sides.contains { $0.natural != nil } }

    /// The bar's height, its line included: its items are as high as a tiny button.
    var barHeight: CGFloat {
        hasBar ? GMButtonTokens.heightTiny + 2 * GMMediaViewTokens.compareBarPaddingY + Self.line : 0
    }

    /// Where the files start: under the bar and the heads.
    var top: CGFloat { barHeight + GMMediaViewTokens.headHeight }

    /// A side's column under the heads. The second one starts after its line.
    func body(_ index: Int, in size: CGSize) -> CGRect {
        let lead = index == 0 ? 0 : size.width / 2 + Self.line
        let end = index == 0 ? size.width / 2 : size.width
        return CGRect(x: lead, y: top, width: max(0, end - lead), height: max(0, size.height - top))
    }

    /// The one zoom that fits both images, in the smaller of the two boxes; their padding stays around them.
    func fitted(_ size: CGSize) -> Double {
        guard fitsBoth else {
            return 1
        }
        let box = body(1, in: size)
        let inset = 2 * GMMediaViewTokens.padding
        // A page tells a box's size in whole points.
        return NZoom.sharedFit(
            sides.map(\.natural),
            box: CGSize(width: box.width.rounded() - inset, height: box.height.rounded() - inset))
    }

    /// What it takes: the room on offer, else its bar, heads and the larger of its two contents.
    @MainActor
    func size(width: CGFloat?, height: CGFloat?, zoom: Double?) -> CGSize {
        if let width, let height {
            return CGSize(width: width, height: height)
        }
        let column = width.map { body(1, in: CGSize(width: $0, height: 0)).width }
        let scale = zoom ?? fitted(CGSize(width: width ?? .greatestFiniteMagnitude, height: .infinity))
        let contents = sides.map { content($0, width: column, scale: scale) }
        let widest = contents.map(\.width).max() ?? 0
        let highest = contents.map(\.height).max() ?? 0
        return CGSize(width: width ?? 2 * (widest + Self.line), height: height ?? top + highest)
    }

    @MainActor
    private func content(_ side: Side, width: CGFloat?, scale: Double) -> CGSize {
        if let message = side.message {
            let padding = 2 * Self.messagePadding
            let lines = message.layout(width: width.map { max(0, $0 - padding) })
            return CGSize(
                width: lines.width + padding, height: CGFloat(lines.lines.count) * message.line.height + padding)
        }
        guard side.isImage else {
            return .zero
        }
        let drawn = side.natural.map { NImageCanvasLook.drawn($0, scale: scale) } ?? .zero
        let padding = 2 * GMMediaViewTokens.padding
        return CGSize(width: drawn.width + padding, height: drawn.height + padding)
    }

    /// A head's words: how wide the label may be, and where the info starts, from the column's left.
    static func head(column: CGFloat, info: CGFloat?) -> (label: CGFloat, info: CGFloat) {
        let room = max(0, column - 2 * GMMediaViewTokens.headPaddingX)
        guard let info else {
            return (room, 0)
        }
        // The info keeps its width; in a column too narrow for it, it runs over the end.
        let label = max(0, room - info - GMMediaViewTokens.headGap)
        return (label, GMMediaViewTokens.headPaddingX + max(label + GMMediaViewTokens.headGap, room - info))
    }

    /// The whole name for a tooltip while the pointer is on a side's label.
    @MainActor
    func help(at point: CGPoint, in size: CGSize) -> String? {
        guard point.y >= barHeight, point.y < top else {
            return nil
        }
        for (index, side) in sides.enumerated() {
            let column = body(index, in: size)
            let words = Self.head(column: column.width, info: side.info?.layout(width: nil).width)
            let start = column.minX + GMMediaViewTokens.headPaddingX
            let width = min(words.label, side.label.layout(width: words.label).width)
            if !side.label.text.isEmpty, point.x >= start, point.x < start + width {
                return side.label.text
            }
        }
        return nil
    }

    /// What VoiceOver reads for the heads and the messages.
    var spoken: String {
        sides
            .map { side in
                [side.label.text, side.info?.text ?? "", side.message?.text ?? ""]
                    .filter { !$0.isEmpty }.joined(separator: ", ")
            }
            .filter { !$0.isEmpty }.joined(separator: "; ")
    }
}

/// Where the compare was placed, fractions kept, and its size.
final class NMediaComparePlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var size = CGSize.zero
}
