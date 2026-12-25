import CoreGraphics

/// Turns a trackpad pinch, which arrives as many small changes, into zoom steps: one each time the fingers moved the
/// picture a quarter of its size.
struct NPinchSteps {
    static let step: CGFloat = 0.25

    private var pinched: CGFloat = 0

    /// Adds a change; returns whether to zoom in (true) or out (false), or nil for not yet.
    mutating func add(_ magnification: CGFloat) -> Bool? {
        pinched += magnification
        guard abs(pinched) >= Self.step else {
            return nil
        }
        let up = pinched > 0
        pinched = 0
        return up
    }
}
