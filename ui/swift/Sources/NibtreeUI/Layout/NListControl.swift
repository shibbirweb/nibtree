import SwiftUI

/// A filter field above an `NList`, for the list's `field`: keep one next to the field's text, and put
/// `.nibtreeListField(field)` on the field. Its keys then work the list (the web passes the field's DOM element). The
/// list's `onKeyDown` hears a SwiftUI field's keys, not those of an `NInput` or `NSearchField`.
@MainActor
public final class NListField {
    weak var core: NListCore?

    public init() {}
}

/// The web `List`'s `focus()` and `reveal()`: keep one next to the list's state and hand it to `NList.control(_:)`.
@MainActor
public final class NListControl {
    weak var core: NListCore?
    /// The row's index for its id, in the list as it is now.
    var index: ((String) -> Int?)?

    public init() {}

    /// Gives the list the keyboard.
    public func focus() {
        core?.takeFocus?()
    }

    /// Scrolls a row into view after the app changed the items or the selected row: the least needed, or to the middle.
    public func reveal(_ key: String, place: NRevealPlace = .nearest) {
        // The change is laid out by the next frame.
        core?.reveal(place, after: 1 / 60) { [weak self] in self?.index?(key) }
    }
}

extension View {
    /// Lets this field's keys work the `NList` that has the same `field`.
    public func nibtreeListField(_ field: NListField) -> some View {
        onKeyPress(phases: [.down, .repeat]) { press in
            field.core?.fieldKey?(press) ?? .ignored
        }
        // SwiftUI hears no keys of an AppKit field, which the library's own fields are.
        .environment(\.nibtreeFieldList, field)
    }
}

private struct NFieldListKey: EnvironmentKey {
    static let defaultValue: NListField? = nil
}

extension EnvironmentValues {
    /// The list that the keys of an `NInput` or `NSearchField` below work.
    var nibtreeFieldList: NListField? {
        get { self[NFieldListKey.self] }
        set { self[NFieldListKey.self] = newValue }
    }
}
