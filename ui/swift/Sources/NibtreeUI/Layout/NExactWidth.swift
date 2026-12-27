import SwiftUI

/// A view's exact width when SwiftUI would round it up: `NText` sets it to its typographic width, and `NStackLayout`
/// uses it, so text in a row sits where WebKit puts it (WebKit keeps fractions of a point).
public struct NExactWidth: LayoutValueKey {
    public static let defaultValue: CGFloat? = nil
}

/// Set on a stack with `grow`: the stack it sits in gives it the free length on its main axis, like `flex: 1 1 0`.
struct NStackGrows: LayoutValueKey {
    static let defaultValue = false
}

/// Set by a text with `truncate`: a row too narrow for its content shortens it, like a flex item with `min-width: 0`.
/// Everything else in the row keeps its width.
struct NShortens: LayoutValueKey {
    static let defaultValue = false
}

/// Set with `NShortens`: in a row it shortens before its neighbours, like the web's `giveWay`.
struct NGivesWay: LayoutValueKey {
    static let defaultValue = false
}

/// Set with `NStackGrows` on a child that scrolls what does not fit: it may get less than its content's length, like
/// `min-height: 0` with `overflow: auto`.
struct NStackShrinks: LayoutValueKey {
    static let defaultValue = false
}

/// A child's own cross-axis alignment in the stack it sits in, like CSS `align-self`: `NDivider` stretches across a
/// column and centers in a row whatever the stack's `align`.
struct NStackAlignSelf: LayoutValueKey {
    static let defaultValue: NStackAlign? = nil
}

/// Room a child keeps before itself on the stack's main axis, like a CSS margin: `first` when it is the stack's first
/// child (`:first-child`), `other` after another. SectionTitle's `group` keeps more room above all but the first.
struct NStackMargin: LayoutValueKey, Equatable {
    static let defaultValue: NStackMargin? = nil

    let first: CGFloat
    let other: CGFloat
}

/// A child's exact height, for a column: SwiftUI rounds the height of a view that can take the focus up to a whole
/// device pixel, which moves everything under a text area of 17.4 point lines.
struct NExactHeight: LayoutValueKey {
    static let defaultValue: CGFloat? = nil
}

/// The room under an `inline-flex` control that stands alone in a CSS block, such as a checkbox in a question's body:
/// it sits on the line's baseline like a word, and the line keeps room for letters that go below.
struct NInlineRoom: LayoutValueKey {
    static let defaultValue: CGFloat = 0
}
