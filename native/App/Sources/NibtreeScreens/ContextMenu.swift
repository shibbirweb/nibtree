import NibtreeUI
import SwiftUI

/// The menu of a right click, at a point of the window (`src/lib/ui/menu.svelte.ts`). Each window has one at most.
public struct WindowContextMenu: Identifiable {
    /// Another one each time, so that every menu starts fresh.
    public let id = UUID()
    let items: [NMenuItem]
    /// From the top left of the window's content.
    let point: CGPoint
    /// Opened by a key, so its first item is lit.
    let byKeyboard: Bool
}

extension WindowChrome {
    /// Opens a menu in place of the one that is open. One without items does not open.
    func openContextMenu(_ items: [NMenuItem], at point: CGPoint, byKeyboard: Bool = false) {
        contextMenu = items.isEmpty ? nil : WindowContextMenu(items: items, point: point, byKeyboard: byKeyboard)
    }
}

/// Shows it over everything else in the window. `NMenu` keeps it inside, whatever the point.
struct ContextMenuHost: View {
    let chrome: WindowChrome

    var body: some View {
        if let menu = chrome.contextMenu {
            NMenu(
                items: menu.items, x: menu.point.x, y: menu.point.y, keyboard: menu.byKeyboard,
                onclose: { _, _ in
                    if chrome.contextMenu?.id == menu.id {
                        chrome.contextMenu = nil
                    }
                }
            )
            .id(menu.id)
        }
    }
}
