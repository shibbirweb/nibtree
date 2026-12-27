import NibtreeTokens
import SwiftUI

/// How the code of all editors, diffs and merge panes is set, beside its family: ui/web's `--code-size`,
/// `--code-weight` and `--code-line-height`, and its ligatures. `NTypography.use` changes it for the whole program.
public struct NCodeFont: Hashable, Sendable {
    public var size: CGFloat
    /// Any CSS weight from 100 to 900. Bold code is 200 more.
    public var weight: Int
    /// The height of a row, as a share of the size.
    public var lineHeight: Double
    public var ligatures: Bool

    public init(
        size: CGFloat = GMFontSize.code, weight: Int = 400, lineHeight: Double = 1.25, ligatures: Bool = false
    ) {
        self.size = size
        self.weight = weight
        self.lineHeight = lineHeight
        self.ligatures = ligatures
    }

    @MainActor static var current: NCodeFont { NTypography.code }

    /// Line numbers and signs, which have the code's size and weight.
    @MainActor static var numbers: NTypography.FontKey {
        NTypography.FontKey(
            GMTextStyles.code, size: current.size, face: current.weight == 400 ? nil : current.weight)
    }
}
