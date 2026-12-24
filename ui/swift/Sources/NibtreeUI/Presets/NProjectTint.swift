import NibtreeTokens

/// A project's color (its Welcome tile), which lights the window's top left corner: `NAppHeader`'s `tint`.
public enum NProjectTint: String, CaseIterable, Sendable {
    case none, blue, green, magenta, cyan, red

    /// The theme's terminal color of that name.
    public var token: GMColorToken? {
        switch self {
        case .none: nil
        case .blue: .termBlue
        case .green: .termGreen
        case .magenta: .termMagenta
        case .cyan: .termCyan
        case .red: .termRed
        }
    }
}
