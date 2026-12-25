import SwiftUI

/// Sends a button's open menu up to the view with `.nibtreePopovers()`, so nothing around the button cuts it off.
/// Nothing to see: put it over the button while the menu is open. `menu` gets where the button is in the room the menu
/// floats over. A click on the button does not count as one outside the menu, so the button can close it.
struct NMenuMark: View {
    let watch: NMenuWatch
    let menu: @MainActor (CGRect) -> NMenu

    var body: some View {
        let (watch, menu) = (watch, menu)
        let id = ObjectIdentifier(watch)
        let shown: @MainActor (CGRect) -> AnyView = { AnyView(menu($0).watched(by: watch)) }
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { watch.trigger = $0 }
            .anchorPreference(key: NPopoverFloats.self, value: .bounds) { anchor in
                [NPopoverFloat(id: id, anchor: anchor, look: nil, panel: shown)]
            }
    }
}
