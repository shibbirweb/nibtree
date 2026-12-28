import AppKit
import SwiftUI

extension NRow {
    /// The row with the web's `onhover` and `oncontextmenu`, for a row that is in no list. `onPoint` is told when the
    /// pointer moves on the row, but not when the row scrolls under a pointer that rests. `onContextMenu` gets a right
    /// click's spot in the window, from its content's top left. They cost a row nothing that does not ask for them.
    public func hearsPointer(
        onPoint: (() -> Void)? = nil, onContextMenu: ((CGPoint) -> Void)? = nil
    ) -> some View {
        modifier(NRowPointer(onPoint: onPoint, onContextMenu: onContextMenu))
    }
}

extension NFileRow {
    /// The row with the web's `oncontextmenu`: a right click's spot in the window, from its content's top left. It
    /// selects nothing.
    public func hearsPointer(onContextMenu: @escaping (CGPoint) -> Void) -> some View {
        modifier(NRowPointer(onPoint: nil, onContextMenu: onContextMenu))
    }
}

private struct NRowPointer: ViewModifier {
    let onPoint: (() -> Void)?
    let onContextMenu: ((CGPoint) -> Void)?
    @State private var kept = NRowPointerKept()

    func body(content: Content) -> some View {
        // The row may stand for something else by the next click, with the pointer still on it.
        let kept = kept
        kept.onPoint = onPoint
        kept.onContextMenu = onContextMenu
        return content
            .onContinuousHover { phase in
                switch phase {
                case .active: kept.pointed()
                case .ended: kept.watch.stop()
                }
            }
            .onDisappear { kept.watch.stop() }
    }
}

@MainActor
private final class NRowPointerKept {
    var onPoint: (() -> Void)?
    var onContextMenu: ((CGPoint) -> Void)?
    let watch = NActivityBarWatch()

    func pointed() {
        if NPointerRest.shared.moved(to: NSEvent.mouseLocation) {
            onPoint?()
        }
        if onContextMenu != nil {
            watch.start { [weak self] event in self?.opensMenu(event) ?? false }
        }
    }

    /// Whether the row used an event, which the app then does not get.
    private func opensMenu(_ event: NSEvent) -> Bool {
        guard NActivityBarWatch.opensMenu(event), let onContextMenu, let window = event.window,
            let spot = NPopoverWatch.spot(event.locationInWindow, in: window)
        else {
            return false
        }
        onContextMenu(spot)
        return true
    }
}

/// Where the pointer was last heard of on a row: SwiftUI tells of a pointer over a row also when only the row moved.
@MainActor
final class NPointerRest {
    static let shared = NPointerRest()
    private var spot: CGPoint?

    init() {}

    /// Whether the pointer moved since the last time. The first time says nothing: it may have been there before the
    /// row was.
    func moved(to now: CGPoint) -> Bool {
        defer { spot = now }
        return spot != nil && spot != now
    }
}
