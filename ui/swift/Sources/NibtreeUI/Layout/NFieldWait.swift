import AppKit

/// The keys that come between the opening of a layer and the moment its text field has the keyboard. They wait: the
/// view that had the keyboard before may be a text, which must not get them.
@MainActor
final class NFieldWait {
    private var waiting: (selects: Bool, keys: [NSEvent])?
    /// Counts the waits, as a layer may open again while the time of the last one still runs.
    private(set) var count = 0
    /// What becomes of the keys when the field never gets the keyboard, whatever the reason.
    private let dropsLate: Bool
    /// Puts a key into the app's queue; a test has one of its own.
    var post: (_ key: NSEvent, _ atStart: Bool) -> Void = { NSApplication.shared.postEvent($0, atStart: $1) }

    init(dropsLate: Bool) {
        self.dropsLate = dropsLate
    }

    var isRunning: Bool { waiting != nil }

    /// `selects` is whether the text in the field is, once that has the keyboard.
    func start(selects: Bool) {
        waiting = (selects, [])
        count += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self, count = self.count] in
            guard let self, count == self.count, isRunning else {
                return
            }
            if dropsLate {
                waiting = nil
            } else {
                end(count)
            }
        }
    }

    func keep(_ key: NSEvent) {
        waiting?.keys.append(key)
    }

    func stop() {
        waiting = nil
    }

    /// The field has the keyboard. AppKit selects a field's whole text then; the caret goes to the end instead, so that
    /// typing goes on after what is there, unless the text is to be selected.
    func fieldIsReady(_ editor: @escaping @MainActor () -> NSTextView?) {
        // AppKit selects it after it told so.
        DispatchQueue.main.async { [weak self, count = self.count] in
            guard let self, count == self.count, let (selects, _) = waiting else {
                return
            }
            if selects {
                editor()?.selectAll(nil)
            } else {
                editor()?.moveToEndOfDocument(nil)
            }
            end(count)
        }
    }

    /// Ends one wait, not a later one. The keys go before those that came to the app's queue meanwhile.
    func end(_ wait: Int) {
        guard wait == count, let keys = waiting?.keys else {
            return
        }
        waiting = nil
        keys.reversed().forEach { post($0, true) }
    }
}
