import NibtreeTokens
import SwiftUI

/// `message` is a question and its buttons, `form` the Git dialogs, `split` Settings' side column and content, `panel`
/// a large panel with a scrolling body, `view` a tall centered box whose body is one view without padding.
public enum NDialogVariant: String, CaseIterable, Sendable {
    case message, form, split, panel, view

    /// The width a dialog of this kind has when none is chosen.
    var defaultWidth: NDialogWidth {
        switch self {
        case .message, .split: .small
        case .form: .normal
        case .panel: .large
        case .view: .full
        }
    }
}

/// 460, 520, 560, 620, 760 or 1200 points; a split dialog has its own size.
public enum NDialogWidth: String, CaseIterable, Sendable {
    case small, normal, medium, large, xlarge, full

    var points: CGFloat {
        switch self {
        case .small: GMDialogWidth.small
        case .normal: GMDialogWidth.normal
        case .medium: GMDialogWidth.medium
        case .large: GMDialogWidth.large
        case .xlarge: GMDialogWidth.xlarge
        case .full: GMDialogWidth.full
        }
    }
}

/// Dialog.svelte's sizes for its variant and width.
struct NDialogLook: Sendable {
    /// The CSS `1px solid` border.
    static let border: CGFloat = NPopupBox.border

    let variant: NDialogVariant
    let width: NDialogWidth
    let urgent: Bool
    /// The plain title, when no `NDialogHead` draws it.
    let title: NTextSpec
    /// The line the footnote's text sits on, in the dialog's own font.
    let strut: NLineBox

    @MainActor
    init(title: String, variant: NDialogVariant, width: NDialogWidth?, urgent: Bool) {
        self.variant = variant
        self.width = width ?? variant.defaultWidth
        self.urgent = urgent
        let size = variant == .split ? GMFontSize.heading : nil
        let font = NTypography.FontKey(GMTextStyles.title, size: size)
        self.title = NTextSpec(
            text: title, font: font, kerning: 0, tabular: false, truncate: false,
            line: NTextMetrics.lineBox(font, lineHeight: nil), tone: .text, strike: false)
        strut = NTextMetrics.lineBox(NTypography.FontKey(GMTextStyles.body), lineHeight: nil)
    }

    /// Panel and view dialogs: a head with a close button.
    var boxed: Bool { variant == .panel || variant == .view }

    /// Its height does not follow its content, which is cut off at the rounded corners (`overflow: hidden`).
    var fixed: Bool { variant == .split || variant == .view }

    /// The web's `z-index` (`logic/dialogLayout.ts`): a form opens under a question it may ask, and an urgent dialog
    /// shows over every other.
    var layer: Double {
        if urgent {
            return 950
        }
        switch variant {
        case .message: return 900
        case .form, .split: return 850
        case .panel: return 855
        case .view: return 840
        }
    }

    var radius: CGFloat {
        switch variant {
        case .message, .form: GMDialogTokens.radius
        case .split: GMSplitDialogTokens.radius
        case .panel, .view: GMPanelDialogTokens.radius
        }
    }

    /// The border and the padding around the whole column.
    var insets: EdgeInsets {
        let (top, x, bottom): (CGFloat, CGFloat, CGFloat) =
            switch variant {
            case .message: (GMDialogTokens.paddingTop, GMDialogTokens.paddingX, GMDialogTokens.paddingBottom)
            case .form:
                (GMFormDialogTokens.paddingTop, GMFormDialogTokens.paddingX, GMFormDialogTokens.paddingBottom)
            case .split, .panel, .view: (0, 0, 0)
            }
        let border = Self.border
        return EdgeInsets(top: top + border, leading: x + border, bottom: bottom + border, trailing: x + border)
    }

    var bodyGap: CGFloat { variant == .form ? GMFormDialogTokens.bodyGap : 0 }

    /// A panel's padding, which scrolls with its content, and a view's line above it.
    var bodyInsets: EdgeInsets {
        switch variant {
        case .panel:
            EdgeInsets(
                top: GMPanelDialogTokens.bodyPaddingTop, leading: GMPanelDialogTokens.bodyPaddingX,
                bottom: GMPanelDialogTokens.bodyPaddingBottom, trailing: GMPanelDialogTokens.bodyPaddingX)
        case .view: EdgeInsets(top: Self.border, leading: 0, bottom: 0, trailing: 0)
        case .message, .form, .split: EdgeInsets()
        }
    }

    /// Between the content and the row of actions.
    var footMargin: CGFloat {
        switch variant {
        case .form: GMFormDialogTokens.actionsTop
        case .panel: 0
        case .message, .split, .view: GMDialogTokens.actionsTop
        }
    }

    /// A panel's footer has a line above it and its own padding.
    var footInsets: EdgeInsets {
        guard variant == .panel else {
            return EdgeInsets()
        }
        return EdgeInsets(
            top: GMPanelDialogTokens.footPaddingTop + Self.border, leading: GMPanelDialogTokens.bodyPaddingX,
            bottom: GMPanelDialogTokens.footPaddingBottom, trailing: GMPanelDialogTokens.bodyPaddingX)
    }

    var footGap: CGFloat { variant == .panel ? GMPanelDialogTokens.footGap : GMDialogTokens.actionsGap }

    /// The split dialog's side column: its padding and the line at its end.
    var navInsets: EdgeInsets {
        EdgeInsets(
            top: GMSplitDialogTokens.navPaddingTop, leading: GMSplitDialogTokens.navPaddingX,
            bottom: GMSplitDialogTokens.navPaddingBottom, trailing: GMSplitDialogTokens.navPaddingX + Self.border)
    }

    /// The dialog's width in a room, which leaves some of the window at both sides.
    func width(in room: CGSize) -> CGFloat {
        let chosen = variant == .split ? GMSplitDialogTokens.width : width.points
        return max(0, min(chosen, room.width - 2 * GMSpace.s8))
    }

    /// The height of a `fixed` dialog and the most a form or a panel takes before its body scrolls; nil for a message.
    func height(in room: CGSize) -> CGFloat? {
        switch variant {
        case .message: nil
        case .form: room.height * 0.8
        case .panel: room.height * 0.84
        case .split: min(GMSplitDialogTokens.height, room.height * 0.84)
        case .view: max(0, min(GMViewDialogTokens.height, room.height - 2 * GMSpace.s11))
        }
    }

    /// A dialog of this size in the room: centered across, at its variant's share of the height from the top; a view
    /// in the middle.
    func box(_ size: CGSize, in room: CGSize) -> CGRect {
        let top: CGFloat =
            switch variant {
            case .message: room.height * 0.14
            case .form: room.height * 0.1
            case .split, .panel: room.height * 0.08
            case .view: (room.height - size.height) / 2
            }
        return CGRect(origin: CGPoint(x: (room.width - size.width) / 2, y: top), size: size)
    }
}

/// A fixed dialog inside its border, where its content shows.
struct NDialogInside: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let border = NDialogLook.border
        return Path(
            roundedRect: rect.insetBy(dx: border, dy: border), cornerRadius: max(0, radius - border),
            style: .circular)
    }
}

/// The line above a panel's footer; nothing when the footer is empty.
struct NDialogLine: View {
    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                context.withCGContext { cg in
                    cg.setFillColor(palette.cgColor(.borderStrong))
                    cg.fill(CGRect(x: 0, y: 0, width: size.width, height: min(size.height, NDialogLook.border)))
                }
            }
        }
    }
}
