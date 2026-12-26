/// Reads of the same thing, one after the other: asked for while one runs, it runs once more after it, however often it
/// was asked. So an older answer never comes after a newer one.
@MainActor
final class ReadQueue {
    private var running: [String: Task<Void, Never>] = [:]
    private var again: Set<String> = []

    /// Returns when a read that began after this call has ended.
    func run(_ key: String, _ read: @escaping @MainActor () async -> Void) async {
        if let task = running[key] {
            again.insert(key)
            await task.value
            return
        }
        let task = Task {
            repeat {
                again.remove(key)
                await read()
            } while again.contains(key)
            running[key] = nil
        }
        running[key] = task
        await task.value
    }
}

/// Lets a few in at once; the others wait in the order they came.
@MainActor
final class ReadSlots {
    private var free: Int
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(_ count: Int) {
        free = count
    }

    func enter() async {
        if free > 0 {
            free -= 1
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    /// The slot goes straight to the next one waiting.
    func leave() {
        if waiting.isEmpty {
            free += 1
        } else {
            waiting.removeFirst().resume()
        }
    }
}
