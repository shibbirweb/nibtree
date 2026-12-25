import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The icons at an edge of the window (`src/lib/views/ActivityBar.svelte` and `RightActivityBar.svelte`). Each can be
/// dragged to either bar, or moved by the menu of a right click.
struct WindowActivityBar: View {
    let side: WindowSide
    let inputs: ActivityInputs
    let settings: SettingsStore
    let chrome: WindowChrome

    var body: some View {
        let isLeft = side == .left
        let top: ActivitySlot = isLeft ? .leftTop : .rightTop
        let bottom: ActivitySlot = isLeft ? .leftBottom : .rightBottom
        let barSide: NActivityBarSide = isLeft ? .left : .right
        NActivityBar(
            entries: entries(of: top) + [NActivityEntry.spacer] + entries(of: bottom), active: .constant(nil),
            label: isLeft ? "Sidebar" : "Right sidebar", side: barSide,
            movable: true, onSelect: { select($0) }, onMove: { move($0, to: $1) },
            onContextMenu: { openMenu(of: $0, at: $1) })
    }

    private func entries(of slot: ActivitySlot) -> [NActivityEntry] {
        inputs.items(in: slot).map { item -> NActivityEntry in
            let tone: NBadge.Tone =
                switch item.badgeTone {
                case .accent: .accent
                case .danger: .danger
                case .warning: .warning
                }
            return .item(
                NActivityItem(
                    id: item.activity.rawValue, icon: GMIconName(rawValue: item.icon) ?? .file, label: item.label,
                    badge: item.badge > 0 ? item.badge : nil, dot: item.hasDot, smallIcon: item.isSmall,
                    active: item.isActive, title: item.title, badgeTone: tone))
        }
    }

    /// The Log and the terminal have nothing to open before parts 35 and 49.
    private func select(_ id: String) {
        guard let panel = Activity(rawValue: id)?.panel else {
            return
        }
        settings.update { $0.togglePanel(panel) }
    }

    private func move(_ id: String, to target: NActivityTarget) {
        guard let activity = Activity(rawValue: id), let slot = ActivitySlot(rawValue: target.slot.rawValue) else {
            return
        }
        settings.update { $0.moveActivity(activity, to: slot, at: target.index) }
    }

    private func openMenu(of id: String, at spot: CGPoint) {
        guard let activity = Activity(rawValue: id) else {
            return
        }
        chrome.openContextMenu(Self.items(inputs.menu(of: activity), of: activity, settings), at: spot)
    }

    static func items(_ lines: [ActivityMenuLine], of activity: Activity, _ settings: SettingsStore) -> [NMenuItem] {
        lines.map { line -> NMenuItem in
            switch line {
            case .separator:
                return .separator
            case .move(let slot, let isEnabled):
                return .command(
                    NMenuCommand(label: line.label, disabled: !isEnabled) { [settings] in
                        settings.update { $0.moveActivity(activity, to: slot) }
                    })
            case .reset(let isEnabled):
                return .command(
                    NMenuCommand(label: line.label, disabled: !isEnabled) { [settings] in
                        settings.update { $0.resetActivityLayout() }
                    })
            }
        }
    }
}
