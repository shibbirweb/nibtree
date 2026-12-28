/// Waits that end in time even when the core never answers.
@MainActor
public enum TimeLimit {
    /// Returns when the task is done or the time is up. The task goes on.
    public static func wait(_ limit: Duration, for task: Task<Void, Never>) async {
        let turn = Turn()
        await withCheckedContinuation { waiting in
            turn.waiting = waiting
            Task {
                await task.value
                turn.go()
            }
            Task {
                try? await Task.sleep(for: limit)
                turn.go()
            }
        }
    }

    /// Lets the one who waits go on, once.
    @MainActor
    private final class Turn {
        var waiting: CheckedContinuation<Void, Never>?

        func go() {
            waiting?.resume()
            waiting = nil
        }
    }
}

/// Work that nobody has to wait for: it is looked at now and then whether it is done.
@MainActor
final class OpenEnded<Value: Sendable> {
    /// Nil until it is done.
    private(set) var value: Value?

    init(_ work: @escaping @MainActor () async -> Value) {
        Task {
            value = await work()
        }
    }
}
