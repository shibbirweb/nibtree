import AppKit

/// The keys that are typed while the view they are for is still on its way: a popup that is not in the window yet, or
/// the file that Back goes to. They wait here, as whatever has the keyboard until then may be the text of a file.
@MainActor
final class EarlyKeys {
    enum Reason {
        case popup, file
    }

    /// What is on its way now.
    var reason: () -> Reason? = { nil }
    /// Whether it came, once nothing is on its way.
    var hasCome: (Reason) -> Bool = { _ in true }
    /// These are not for it.
    var isExempt: (NSEvent) -> Bool = { _ in false }

    /// As long as a file may take to open.
    private static let limit = Duration.seconds(20)
    private var keys: [NSEvent] = []
    private var last = Reason.file

    /// True when it keeps the key.
    func hold(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown else {
            return false
        }
        if let now = reason() {
            last = now
        } else if keys.isEmpty {
            return false
        }
        guard !isExempt(event) else {
            return false
        }
        keys.append(event)
        if keys.count == 1 {
            Task {
                await release()
            }
        }
        return true
    }

    /// Gives them to the app again, before what came to its queue meanwhile. Without the view they are for they go
    /// nowhere.
    private func release() async {
        let end = ContinuousClock.now + Self.limit
        while reason() != nil, ContinuousClock.now < end {
            try? await Task.sleep(for: .milliseconds(5))
        }
        let waited = keys
        keys = []
        if reason() == nil, hasCome(last) {
            waited.reversed().forEach { NSApplication.shared.postEvent($0, atStart: true) }
        }
    }
}
