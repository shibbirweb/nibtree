/// The size of code that the wheel with Ctrl or Cmd, a pinch, and View > Zoom In and Zoom Out give
/// (`src/lib/editor/wheelZoom.ts`).
public struct WheelZoom: Sendable {
    /// How far the wheel goes for one step; a notch of a mouse is about 100.
    private static let distance = 50.0
    private static let step = 0.5
    private static let sizes = Preferences.editorFontSizes
    private var pending = 0.0

    public init() {}

    /// The next size. Small distances add up, so that a gentle pinch changes it too; negative ones make it larger. A
    /// line counts as 40 points.
    public mutating func size(from size: Double, distance: Double, isInLines: Bool = false) -> Double {
        pending += isInLines ? distance * 40 : distance
        let steps = (abs(pending) / Self.distance).rounded(.down)
        let sign: Double = pending < 0 ? -1 : 1
        pending -= sign * steps * Self.distance
        let next = size - sign * steps * Self.step
        let clamped = min(Self.sizes.upperBound, max(Self.sizes.lowerBound, next))
        if clamped != next {
            // It does not wind up past the end.
            pending = 0
        }
        return clamped
    }

    /// One point larger or smaller, to a half.
    public static func stepped(_ size: Double, by points: Double) -> Double {
        // JavaScript rounds a half up.
        let next = ((size + points) / step + 0.5).rounded(.down) * step
        return min(sizes.upperBound, max(sizes.lowerBound, next))
    }
}
