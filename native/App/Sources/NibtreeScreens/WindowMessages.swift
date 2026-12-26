import NibtreeKit
import NibtreeUI
import SwiftUI

/// What a window tells: every message goes into the Notifications panel's list, and pops up as a toast unless that
/// panel is shown or Do Not Disturb keeps it away (`src/lib/ui/toast.svelte.ts`). A message's link runs once, from the
/// toast or from the list.
@MainActor
public final class WindowMessages {
    public let notifications: NotificationStore
    let toasts: NToastStore
    private let store: WorkspaceStore
    private let settings: SettingsStore
    /// The toast of a message while it is up.
    private var toastIds: [Int: Int] = [:]

    public convenience init(store: WorkspaceStore, settings: SettingsStore) {
        self.init(store: store, settings: settings, toasts: NToastStore())
    }

    init(
        store: WorkspaceStore, settings: SettingsStore, toasts: NToastStore,
        notifications: NotificationStore = NotificationStore()
    ) {
        self.store = store
        self.settings = settings
        self.toasts = toasts
        self.notifications = notifications
        toasts.onShow = { [notifications] item in notifications.popsUp(Self.kind(of: item.kind)) }
        store.onNote = { [weak self] note in
            self?.show(note.kind, note.title, detail: note.detail, source: note.source)
        }
        follow()
    }

    /// Tells something; returns its id in the list. `time` is for a picture, whose messages are not of now.
    @discardableResult
    func show(
        _ kind: NotificationKind, _ title: String, detail: String? = nil, action: NotificationAction? = nil,
        source: String? = nil, time: Date? = nil
    ) -> Int {
        // The panel may have opened or closed a moment ago.
        apply(isPanelShown: isPanelShown, doNotDisturb: doNotDisturb)
        let notificationId = notifications.record(
            kind, title, detail: detail, action: action, source: source, time: time)
        let link = action.map { action in
            NToastAction(label: action.label) { [weak self] in
                self?.notifications.runAction(notificationId)
            }
        }
        toastIds[notificationId] = toasts.show(
            Self.look(of: kind), title, detail: detail, action: link, source: source)
        let shown = Set(toasts.items.map(\.id))
        toastIds = toastIds.filter { shown.contains($0.value) }
        return notificationId
    }

    /// The link of a message in the list; its toast goes if it is still up.
    func runAction(_ notificationId: Int) {
        if let toastId = toastIds.removeValue(forKey: notificationId) {
            toasts.dismiss(toastId)
        }
        notifications.runAction(notificationId)
    }

    // MARK: The panel and the setting

    /// Without a folder there are no panels, whatever the state says.
    private var isPanelShown: Bool {
        !store.folders.isEmpty && settings.state.panels.shown.contains(.notifications)
    }

    private var doNotDisturb: Bool { settings.preferences[Preferences.notificationsDoNotDisturb] }

    /// Follows what the window shows, as the panel also opens from the menu, the bars and the last session.
    private func follow() {
        let (isShown, isQuiet) = withObservationTracking {
            (isPanelShown, doNotDisturb)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.follow()
            }
        }
        apply(isPanelShown: isShown, doNotDisturb: isQuiet)
    }

    private func apply(isPanelShown: Bool, doNotDisturb: Bool) {
        if notifications.doNotDisturb != doNotDisturb {
            notifications.doNotDisturb = doNotDisturb
        }
        notifications.setShown(isPanelShown)
    }

    // MARK: The kinds, which the library has too

    static func look(of kind: NotificationKind) -> NNotificationKind {
        switch kind {
        case .info: .info
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
    }

    private static func kind(of look: NNotificationKind) -> NotificationKind {
        switch look {
        case .info: .info
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
    }
}

/// The toasts of a window, over everything in it.
struct MessageToasts: View {
    let messages: WindowMessages

    var body: some View {
        let toasts = messages.toasts
        NToastHost(
            items: toasts.items, ondismiss: { toasts.dismiss($0) }, onaction: { toasts.runAction($0) },
            onhold: { toasts.hold($0, $1) })
    }
}

extension SettingsStore {
    func toggleDoNotDisturb() {
        set(
            Preferences.notificationsDoNotDisturb, to: !preferences[Preferences.notificationsDoNotDisturb])
    }
}
