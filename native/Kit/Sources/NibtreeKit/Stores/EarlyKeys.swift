/// The keys that are typed while the view they are for is still on its way: a list that is not in the window yet, or
/// the file that Back goes to. They wait here, as whatever has the keyboard until then may be the text of a file. None
/// waits for a view they left, or for longer than a file may take to open. `Key` is the app's event.
@MainActor
public final class EarlyKeys<Key> {
    /// What is on its way. Its number tells it from the one before.
    public typealias Wait = EarlyWait

    /// All that is, the first one before the others.
    public var waits: () -> [Wait] = { [] }
    /// The person went elsewhere since.
    public var isLeft: (Wait) -> Bool = { _ in false }
    /// Whether it came, once nothing is on its way: its keys go on then.
    public var hasCome: (Wait) -> Bool = { _ in true }
    /// Gives keys to the app again, before what came to its queue meanwhile.
    public var deliver: ([Key]) -> Void = { _ in }

    private let limit: Duration
    private var keys: [Key] = []
    private var last: Wait?
    /// Nothing is held for these any more.
    private var givenUp: Set<Wait> = []

    public init(limit: Duration = .seconds(20)) {
        self.limit = limit
    }

    /// What keys are held for now.
    private var current: Wait? {
        let waits = waits()
        givenUp.formIntersection(waits)
        for wait in waits where !givenUp.contains(wait) {
            guard isLeft(wait) else {
                return wait
            }
            giveUp(wait)
        }
        return nil
    }

    public var isHolding: Bool { current != nil || !keys.isEmpty }

    /// True when it keeps the key.
    public func hold(_ key: Key) -> Bool {
        if let now = current {
            last = now
        } else if keys.isEmpty {
            return false
        }
        keys.append(key)
        if keys.count == 1 {
            Task {
                await release()
            }
        }
        return true
    }

    /// The person pressed somewhere: what is typed from now on is for that place.
    public func leave() {
        waits().forEach { giveUp($0) }
    }

    /// What was typed for it goes nowhere.
    private func giveUp(_ wait: Wait) {
        givenUp.insert(wait)
        if last == wait {
            keys = []
        }
    }

    private func release() async {
        var ends: [Wait: ContinuousClock.Instant] = [:]
        while !keys.isEmpty, let now = current {
            last = now
            let end = ends[now] ?? ContinuousClock.now + limit
            ends[now] = end
            guard ContinuousClock.now < end else {
                giveUp(now)
                break
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        let held = keys
        keys = []
        if !held.isEmpty, let last, hasCome(last) {
            deliver(held)
        }
    }
}

public enum EarlyWait: Hashable, Sendable {
    /// A list of the Navigation Bar.
    case list(Int)
    /// A popup that searches.
    case popup(Int)
    /// A step of Back or Forward.
    case step(Int)
    /// The text of a tab that came to the screen in place of the one with the keyboard.
    case text(Int)
}

extension KeyRouter {
    /// Commands that change or save a text, or look something up in it. On the way to a file they are for that one.
    private static let textCommands: Set<CommandId> = CommandId.editorCommands.union([
        .editUndo, .editRedo, .editDelete, .editSelectAll, .fileSave, .fileSaveAll, .fileRevert,
    ])
    private static let clipboard = ["KeyX", "KeyC", "KeyV"].map { Keybinding(code: $0, command: true) }
    /// These move or type also with Command.
    private static let moving: Set<String> = ["Backspace", "Delete", "Enter", "NumpadEnter", "Home", "End"]

    /// Whether a key types, moves or acts on the text that has the keyboard. All others go on at once, such as Close
    /// Tab and Quit.
    public func isForText(_ press: PressedKey) -> Bool {
        let commands = commands(for: press)
        if !commands.isEmpty {
            return commands.allSatisfy { Self.textCommands.contains($0) }
        }
        guard press.binding.command else {
            return true
        }
        return Self.clipboard.contains { press.matches($0) } || press.binding.code.hasPrefix("Arrow")
            || Self.moving.contains(press.binding.code)
    }
}
