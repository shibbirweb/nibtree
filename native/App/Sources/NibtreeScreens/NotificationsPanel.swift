import NibtreeKit
import NibtreeUI
import SwiftUI

/// Every message of this session, newest first, with any link that still works
/// (`src/lib/notifications/NotificationsPanel.svelte`). While it is shown nothing pops up as a toast.
struct NotificationsPanel: View {
    let messages: WindowMessages
    let settings: SettingsStore

    var body: some View {
        let notifications = messages.notifications
        let entries = notifications.list.entries
        let isQuiet = settings.preferences[Preferences.notificationsDoNotDisturb]
        NStack(gap: .none, grow: true) {
            NPanelHeader(title: "Notifications") {
                NIconButton(
                    icon: isQuiet ? .bellOff : .bell, label: "Do Not Disturb", iconSize: .medium, size: .compact,
                    active: isQuiet,
                    title: isQuiet
                        ? "Do Not Disturb is on: only errors pop up" : "Do Not Disturb: only errors pop up",
                    action: { settings.toggleDoNotDisturb() })
                NIconButton(
                    icon: .trash, label: "Clear All", iconSize: .medium, size: .compact, disabled: entries.isEmpty,
                    action: { notifications.clear() })
                HidePanelButton(panel: .notifications, settings: settings)
            }
            if entries.isEmpty {
                NEmptyState(
                    title: "No notifications", hint: "Pull, push, fetch and other events show up here.", icon: .bell,
                    variant: .pane)
            } else {
                NStack(gap: .none, grow: true, scroll: .y) {
                    ForEach(entries) { entry in
                        NStack(gap: .none, line: entry.id == entries.first?.id ? .none : .top) {
                            row(entry, isFresh: notifications.fresh.contains(entry.id))
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Messages")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Notifications")
    }

    private func row(_ entry: NotificationEntry, isFresh: Bool) -> some View {
        let label = messages.notifications.offersAction(entry) ? entry.action?.label : nil
        return NNotification(
            kind: WindowMessages.look(of: entry.kind), title: entry.title, detail: entry.detail,
            source: entry.source, time: entry.time, actionLabel: label, variant: .row, unread: isFresh,
            onaction: { messages.runAction(entry.id) }, ondismiss: { messages.notifications.remove(entry.id) })
    }
}
