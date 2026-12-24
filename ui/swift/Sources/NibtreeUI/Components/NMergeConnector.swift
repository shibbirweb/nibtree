import NibtreeTokens
import SwiftUI

/// The pane an `NMergeConnector`'s buttons apply from.
public enum NConnectorSide: String, CaseIterable, Sendable {
    case left, right
}

/// The ribbons' colors: by kind of change, or from the old side's red to the new side's green, with the old side on
/// the left (`oldToNew`) or on the right (`newToOld`).
public enum NConnectorColors: String, CaseIterable, Sendable {
    case kinds, oldToNew, newToOld
}

/// The column between two merge or diff panes: a ribbon per chunk joining its lines on both sides, and the chunk's
/// buttons at its top. The Swift side of ui/web `MergeConnector` (docs/components/MergeConnector.md). The caller
/// measures; this draws, as high as the room it gets.
///
/// Each button (apply the chunk, ignore it, or revert it in its own pane) shows only with its handler, which gets the
/// chunk's `index`; with none the column is narrow. The buttons stay inside the column when their chunk is scrolled
/// past its edge. The Tab key gives the column the focus, the arrows, Home and End move between the buttons, and
/// Return or Space presses one. One canvas draws it all.
public struct NMergeConnector: View {
    private let look: NMergeConnectorLook
    private let onApply: ((Int) -> Void)?
    private let onIgnore: ((Int) -> Void)?
    private let onRevert: ((Int) -> Void)?
    @State private var watch = NMergeConnectorWatch()
    @State private var hovered: NMergeConnectorLook.Spot?
    /// The place in `look.spots` the keyboard is on.
    @State private var current = 0

    public init(
        ribbons: [NConnectorRibbon], side: NConnectorSide, onApply: ((Int) -> Void)? = nil,
        onIgnore: ((Int) -> Void)? = nil, onRevert: ((Int) -> Void)? = nil, applyTitle: String? = nil,
        revertTitle: String? = nil, colors: NConnectorColors = .kinds
    ) {
        self.onApply = onApply
        self.onIgnore = onIgnore
        self.onRevert = onRevert
        look = NMergeConnectorLook(
            ribbons: ribbons, side: side, applies: onApply != nil, ignores: onIgnore != nil, reverts: onRevert != nil,
            applyTitle: applyTitle, revertTitle: revertTitle, colors: colors)
    }

    public var body: some View {
        if look.actions.isEmpty {
            face
        } else {
            face
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): watch.pointer = point
                    case .ended: watch.pointer = nil
                    }
                    follow()
                }
                .onTapGesture(coordinateSpace: .local) { point in
                    press(look.spot(at: point, height: watch.height))
                }
                // The chunks move under a pointer that stays, when the panes scroll.
                .onChange(of: look.ribbons) { follow() }
                .onDisappear { point(at: nil) }
                // Like a button's: the Tab key gives it the focus, a click does not.
                .focusable(!look.ribbons.isEmpty, interactions: .activate)
                .focusEffectDisabled()
                .onKeyPress(keys: [
                    .upArrow, .downArrow, .leftArrow, .rightArrow, .home, .end, .return, .space,
                ]) { event in
                    press(key: event.key)
                }
                .accessibilityRepresentation { spoken }
        }
    }

    private var face: some View {
        let (look, watch, hot, focus) = (look, watch, hovered, focused)
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                watch.height = size.height
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                let lit = [hot, context.environment.isFocused ? focus : nil]
                context.withCGContext { cg in
                    look.draw(lit: lit, size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        // No height of its own, like the web's empty block: a row stretches it.
        .frame(
            minWidth: look.width, idealWidth: look.width, maxWidth: look.width, minHeight: 0, idealHeight: 0,
            maxHeight: .infinity)
    }

    /// The buttons as VoiceOver reads them.
    private var spoken: some View {
        let spots = look.spots
        return VStack {
            ForEach(spots.indices, id: \.self) { place in
                Button(look.title(spots[place])) { press(spots[place]) }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The button the keyboard is on; the last one when chunks are gone.
    private var focused: NMergeConnectorLook.Spot? {
        let spots = look.spots
        return spots.isEmpty ? nil : spots[min(current, spots.count - 1)]
    }

    private func press(_ spot: NMergeConnectorLook.Spot?) {
        guard let spot else {
            return
        }
        switch spot.action {
        case .apply: onApply?(spot.index)
        case .ignore: onIgnore?(spot.index)
        case .revert: onRevert?(spot.index)
        }
    }

    /// A key on the focused button.
    private func press(key: KeyEquivalent) -> KeyPress.Result {
        let count = look.spots.count
        guard count > 0 else {
            return .ignored
        }
        if let move = Self.move(for: key) {
            current = NRoving.next(min(current, count - 1), count: count, key: move)
        } else {
            press(focused)
        }
        return .handled
    }

    static func move(for key: KeyEquivalent) -> NRoving.Key? {
        switch key {
        case .upArrow, .leftArrow: .previous
        case .downArrow, .rightArrow: .next
        case .home: .first
        case .end: .last
        default: nil
        }
    }

    /// Finds the button under the pointer, where it was last seen.
    private func follow() {
        point(at: watch.pointer.flatMap { look.spot(at: $0, height: watch.height) })
    }

    /// The pointer came to a button, or left them: its colors and tooltip.
    private func point(at spot: NMergeConnectorLook.Spot?) {
        guard spot != hovered else {
            return
        }
        if let hovered {
            NHoverHelpHost.hide(look.title(hovered))
        }
        hovered = spot
        if let spot {
            NHoverHelpHost.show(look.title(spot))
        }
    }
}

/// The column's drawn height, and where the pointer is in it: kept without drawing it again.
@MainActor
final class NMergeConnectorWatch {
    var height: CGFloat = 0
    var pointer: CGPoint?
}
