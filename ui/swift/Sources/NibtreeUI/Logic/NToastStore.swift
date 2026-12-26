import AppKit
import Observation

/// Runs something after a while and returns what calls it off. A test gives its own and does not wait.
public struct NToastClock {
    public typealias Work = @MainActor () -> Void

    let after: @MainActor (Duration, @escaping Work) -> Work

    public init(after: @escaping @MainActor (Duration, @escaping Work) -> Work) {
        self.after = after
    }

    @MainActor public static let real = NToastClock { wait, work in
        let sleep = Task { @MainActor in
            try? await Task.sleep(for: wait)
            if !Task.isCancelled {
                work()
            }
        }
        return { sleep.cancel() }
    }
}

/// The toasts of a window's `NToastHost` and when each goes: the Swift side of the app's `toast.svelte.ts`. A toast
/// stays for its kind's time (`NToastItem.timeout`); one under the pointer stays, and goes a little after the pointer
/// left; its action closes it. At most four show, and an older one goes early. VoiceOver reads each new one.
///
/// `onShow` hears every message first, for a history of them: false keeps it off the screen (Do Not Disturb).
@MainActor
@Observable
public final class NToastStore {
    /// toast.svelte.ts's `MAX_TOASTS`.
    public static let mostShown = 4
    /// How long a toast stays after the pointer left it.
    static let afterHold = Duration.milliseconds(2500)

    /// Oldest first, for `NToastHost`.
    public private(set) var items: [NToastItem] = []
    @ObservationIgnored public var onShow: ((NToastItem) -> Bool)?
    @ObservationIgnored private var lastId = 0
    /// What calls off each toast's end; none for one under the pointer.
    @ObservationIgnored private var ends: [Int: NToastClock.Work] = [:]
    @ObservationIgnored private let clock: NToastClock
    @ObservationIgnored private let announce: @MainActor (NToastItem) -> Void

    public convenience init() {
        self.init(clock: .real, announce: { NToastStore.speak($0) })
    }

    public init(clock: NToastClock, announce: @escaping @MainActor (NToastItem) -> Void) {
        self.clock = clock
        self.announce = announce
    }

    /// Shows a message; `timeout` nil is the kind's own time. Returns its id, also for one that `onShow` kept away.
    @discardableResult
    public func show(
        _ kind: NToastItem.Kind, _ title: String, detail: String? = nil, action: NToastAction? = nil,
        source: String? = nil, timeout: Duration? = nil
    ) -> Int {
        lastId += 1
        let words = detail?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let from = source ?? ""
        let item = NToastItem(
            id: lastId, kind: kind, title: title, detail: words.isEmpty ? nil : words, action: action,
            source: from.isEmpty ? nil : from)
        if let onShow, !onShow(item) {
            return item.id
        }
        items.append(item)
        for old in items.dropLast(Self.mostShown) {
            dismiss(old.id)
        }
        close(item.id, after: timeout ?? NToastItem.timeout(kind, hasAction: action != nil))
        announce(item)
        return item.id
    }

    public func dismiss(_ toastId: Int) {
        ends.removeValue(forKey: toastId)?()
        items.removeAll { $0.id == toastId }
    }

    /// The pointer is over a toast, or left it.
    public func hold(_ toastId: Int, _ held: Bool) {
        if held {
            ends.removeValue(forKey: toastId)?()
        } else if items.contains(where: { $0.id == toastId }) {
            close(toastId, after: Self.afterHold)
        }
    }

    /// Closes the toast, then does what its link says.
    public func runAction(_ toastId: Int) {
        let action = items.first { $0.id == toastId }?.action
        dismiss(toastId)
        action?.run()
    }

    private func close(_ toastId: Int, after wait: Duration) {
        ends.removeValue(forKey: toastId)?()
        ends[toastId] = clock.after(wait) { [weak self] in self?.dismiss(toastId) }
    }

    /// What VoiceOver reads for a toast: the kind, the title and the detail, like the web's `alert` and `status`.
    nonisolated static func spoken(_ item: NToastItem) -> String {
        [item.kind.label, item.title, item.detail ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// An error interrupts what VoiceOver is reading; the others wait for it.
    private static func speak(_ item: NToastItem) {
        guard let app = NSApp else {
            return
        }
        let priority: NSAccessibilityPriorityLevel = item.kind == .error ? .high : .medium
        NSAccessibility.post(
            element: app, notification: .announcementRequested,
            userInfo: [.announcement: spoken(item), .priority: priority.rawValue])
    }
}
