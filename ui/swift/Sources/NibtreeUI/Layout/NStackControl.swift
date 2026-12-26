import SwiftUI

/// Scrolls an `NStack` with `scroll` from outside, where the web calls `scrollIntoView` on a child: keep one next to
/// the stack's state and hand it to `NStack.control(_:)`. A stack whose children all fit has nothing to scroll.
@MainActor
public final class NStackControl {
    var show: (@MainActor (String) -> Void)?

    public init() {}

    /// Scrolls the child with this `.id(...)` into view, after the app changed the children: the least needed.
    public func reveal(_ childId: String) {
        // The change is laid out by the next frame.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1 / 60) { [weak self] in
            MainActor.assumeIsolated { self?.show?(childId) }
        }
    }
}
