import NibtreeTokens
import SwiftUI

/// Everything a merge connector draws, and where its buttons are, from MergeConnector.svelte's rules.
struct NMergeConnectorLook: Sendable {
    enum Action: Sendable { case apply, ignore, revert }

    /// One button: its chunk's `index` and what it does. It stays the same button while the chunk moves.
    struct Spot: Equatable, Sendable {
        let index: Int
        let action: Action
    }

    /// The CSS `1px solid` border and the ribbons' `stroke-width: 1`.
    static let line: CGFloat = 1
    /// SVG's own limit for a stroke's sharp corners; Core Graphics starts at 10.
    static let miterLimit: CGFloat = 4

    let ribbons: [NConnectorRibbon]
    let side: NConnectorSide
    let colors: NConnectorColors
    let applyTitle: String?
    let revertTitle: String?
    /// The buttons of each chunk, from left to right.
    let actions: [Action]

    init(
        ribbons: [NConnectorRibbon], side: NConnectorSide, applies: Bool, ignores: Bool, reverts: Bool,
        applyTitle: String?, revertTitle: String?, colors: NConnectorColors
    ) {
        self.ribbons = ribbons
        self.side = side
        self.colors = colors
        self.applyTitle = applyTitle
        self.revertTitle = revertTitle
        // Apply sits next to its own pane: first on the left, last on the right.
        let inward: [Action] = (applies ? [.apply] : []) + (reverts ? [.revert] : []) + (ignores ? [.ignore] : [])
        actions = side == .left ? inward : inward.reversed()
    }

    /// Narrow when it draws ribbons alone.
    var width: CGFloat { actions.isEmpty ? GMMergeViewTokens.ribbonGap : GMMergeViewTokens.gap }

    /// Every button, chunk by chunk: the order the keyboard and VoiceOver go through.
    var spots: [Spot] {
        ribbons.flatMap { ribbon in actions.map { Spot(index: ribbon.index, action: $0) } }
    }

    func title(_ spot: Spot) -> String {
        switch spot.action {
        case .apply:
            let appends = ribbons.first { $0.index == spot.index }?.append ?? false
            return applyTitle ?? "\(appends ? "Append" : "Apply") \(side.rawValue) change"
        case .ignore:
            return "Ignore \(side.rawValue) change"
        case .revert:
            return revertTitle ?? "Revert \(side.rawValue) change"
        }
    }

    /// The buttons' top: at the chunk's first line, but never above or below the column.
    static func buttonTop(_ top: CGFloat, height: CGFloat) -> CGFloat {
        guard height > 0 else {
            return top + 1
        }
        let inset = GMMergeViewTokens.buttonInset
        // A page tells a box's height in whole points.
        return max(inset, min(height.rounded() - GMMergeViewTokens.buttonHeight - inset, top + 1))
    }

    /// The box of a chunk's button at `place` in `actions`. Three buttons are wider than the column, which cuts them.
    func frame(of ribbon: NConnectorRibbon, place: Int, height: CGFloat) -> CGRect {
        let size = CGSize(width: GMMergeViewTokens.buttonWidth, height: GMMergeViewTokens.buttonHeight)
        let step = size.width + GMSpace.s1
        let left = side == .left
            ? GMSpace.s1 + CGFloat(place) * step
            : width - CGFloat(actions.count - place) * step
        let top = Self.buttonTop(side == .left ? ribbon.aTop : ribbon.bTop, height: height)
        return CGRect(origin: CGPoint(x: left, y: top), size: size)
    }

    /// The button at `point`: the last one drawn there, which is on top.
    func spot(at point: CGPoint, height: CGFloat) -> Spot? {
        for ribbon in ribbons.reversed() {
            for (place, action) in actions.enumerated()
            where frame(of: ribbon, place: place, height: height).contains(point) {
                return Spot(index: ribbon.index, action: action)
            }
        }
        return nil
    }

    /// `lit` are the buttons pointed at or with the keyboard's focus.
    @MainActor
    func draw(lit: [Spot?], size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let box = CGRect(origin: .zero, size: size)
        cg.clip(to: box)
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(box)
        cg.setLineWidth(Self.line)
        cg.setMiterLimit(Self.miterLimit)
        for ribbon in ribbons where ribbon.bottom > -Self.line && ribbon.top < size.height + Self.line {
            let path = NMergeGeometry.ribbonPath(ribbon, width: width)
            if colors == .kinds {
                cg.addPath(path)
                cg.setFillColor(palette.cgColor(ribbon.kind.fill))
                cg.setStrokeColor(palette.cgColor(ribbon.kind.edge))
                cg.drawPath(using: .fillStroke)
            } else if ribbon.bottom > ribbon.top {
                // SVG paints no gradient on a shape with no height.
                fade(path, edge: false, palette: palette, in: cg)
                fade(path, edge: true, palette: palette, in: cg)
            }
        }
        for ribbon in ribbons {
            for (place, action) in actions.enumerated() {
                let spot = Spot(index: ribbon.index, action: action)
                button(
                    action, of: ribbon, frame: frame(of: ribbon, place: place, height: size.height),
                    lit: lit.contains(spot), palette: palette, scale: scale, in: cg)
            }
        }
    }

    /// The ribbon, or its edge, filled from the left color to the right one.
    @MainActor
    private func fade(_ path: CGPath, edge: Bool, palette: Palette, in cg: CGContext) {
        guard let gradient = NConnectorFades.gradient(colors, edge: edge, palette: palette) else {
            return
        }
        cg.saveGState()
        cg.addPath(path)
        if edge {
            cg.replacePathWithStrokedPath()
        }
        cg.clip()
        cg.drawLinearGradient(
            gradient, start: .zero, end: CGPoint(x: width, y: 0),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        cg.restoreGState()
    }

    private func button(
        _ action: Action, of ribbon: NConnectorRibbon, frame: CGRect, lit: Bool, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        // WebKit paints boxes and SVGs on whole device pixels.
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        let box = CGRect(x: pixel(frame.minX), y: pixel(frame.minY), width: frame.width, height: frame.height)
        let radius = GMRadius.small
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(.panel))
        cg.fillPath()
        let inner = radius - Self.line
        cg.addPath(outer)
        cg.addPath(
            CGPath(
                roundedRect: box.insetBy(dx: Self.line, dy: Self.line), cornerWidth: inner, cornerHeight: inner,
                transform: nil))
        cg.setFillColor(palette.cgColor(lit ? .textDim : .borderStrong))
        cg.fillPath(using: .evenOdd)

        let color = palette.cgColor(Self.ink(action, kind: ribbon.kind, lit: lit))
        let points = action == .apply ? GMIconSize.compact : GMIconSize.small
        let key = NIconImages.Key(
            name: icon(action), points: points, lineWidth: NIconStroke.bold.width, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        cg.saveGState()
        // A bitmap's y runs up, the canvas's down.
        cg.translateBy(x: pixel(frame.midX - points / 2), y: pixel(frame.midY - points / 2) + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    private func icon(_ action: Action) -> GMIconName {
        switch action {
        case .apply: side == .left ? .chevronsRight : .chevronsLeft
        case .ignore: .x
        case .revert: .discard
        }
    }

    /// An apply button keeps its chunk's color under the pointer; the others turn to the danger color.
    static func ink(_ action: Action, kind: NChunkKind, lit: Bool) -> GMColorToken {
        action == .apply ? kind.edge : lit ? .danger : .textDim
    }

    /// The colors at the column's left and right edge, of the ribbons or of their edges; nil for ribbons by kind.
    static func stops(_ colors: NConnectorColors, edge: Bool) -> (left: GMColorToken, right: GMColorToken)? {
        let old: GMColorToken = edge ? .danger : .diffRemoved
        let new: GMColorToken = edge ? .diffAddedEdge : .diffAdded
        switch colors {
        case .kinds: return nil
        case .oldToNew: return (old, new)
        case .newToOld: return (new, old)
        }
    }
}

extension NChunkKind {
    var fill: GMColorToken {
        switch self {
        case .modified: .diffModified
        case .added: .diffAdded
        case .deleted: .diffDeleted
        case .conflict: .diffConflict
        }
    }

    var edge: GMColorToken {
        switch self {
        case .modified: .diffModifiedEdge
        case .added: .diffAddedEdge
        case .deleted: .diffDeletedEdge
        case .conflict: .diffConflictEdge
        }
    }
}

/// The red to green gradients, made once per theme and direction and kept.
@MainActor
private enum NConnectorFades {
    private struct Key: Hashable {
        let themeId: String
        let colors: NConnectorColors
        let edge: Bool
    }

    private static var made: [Key: CGGradient] = [:]

    static func gradient(_ colors: NConnectorColors, edge: Bool, palette: Palette) -> CGGradient? {
        let key = Key(themeId: palette.themeId, colors: colors, edge: edge)
        if let gradient = made[key] {
            return gradient
        }
        guard let stops = NMergeConnectorLook.stops(colors, edge: edge) else {
            return nil
        }
        let ends = [palette.cgColor(stops.left), palette.cgColor(stops.right)]
        let gradient = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: ends as CFArray, locations: [0, 1])
        made[key] = gradient
        return gradient
    }
}
