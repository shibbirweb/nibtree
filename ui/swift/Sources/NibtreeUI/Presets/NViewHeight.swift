import NibtreeTokens
import SwiftUI

/// How tall a scrolling view is, like ui/web's `ViewHeight`: its content's height, its parent's, or its content's up to
/// a height from the view height tokens.
public enum NViewHeight: String, CaseIterable, Sendable {
    case auto, fill, xsmall, small, medium, large, xlarge

    /// The most points it takes: xsmall 120, small 160, medium 240, large 360, xlarge 468; nil for auto and fill.
    public var points: CGFloat? {
        switch self {
        case .auto, .fill: nil
        case .xsmall: GMViewHeight.xsmall
        case .small: GMViewHeight.small
        case .medium: GMViewHeight.medium
        case .large: GMViewHeight.large
        case .xlarge: GMViewHeight.xlarge
        }
    }
}

/// The row heights a list that draws only the rows in view can count on, from the row height tokens.
public enum NRowHeight: String, CaseIterable, Sendable {
    case compact, normal, relaxed, comfortable

    /// Points: compact 22, normal 24, relaxed 26, comfortable 28.
    public var points: CGFloat {
        switch self {
        case .compact: GMRowHeight.compact
        case .normal: GMRowHeight.normal
        case .relaxed: GMRowHeight.relaxed
        case .comfortable: GMRowHeight.comfortable
        }
    }
}
