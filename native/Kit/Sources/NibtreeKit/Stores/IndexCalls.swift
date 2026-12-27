/// The calls that open and close the indexes behind a window's popups, one after the other: the core has to get them
/// in their order, or an index that was closed goes on telling how far it is.
@MainActor
final class IndexCalls {
    /// What an index says of itself.
    enum News<Progress: Sendable>: Sendable {
        /// The answer to the call that opened it. Messages may overtake it; they are newer.
        case opened(Progress)
        case message(Progress)
        case failed(any Error)
    }

    private var last: Task<Void, Never>?

    /// Opens an index and tells what it says. Cancelling the task ends that.
    func open<Progress: Decodable & Sendable>(
        _ open: @escaping @Sendable () -> CoreStream<Progress>, hear: @escaping @MainActor (News<Progress>) -> Void
    ) -> Task<Void, Never> {
        let opening = Task { [before = last] () -> CoreStream<Progress> in
            await before?.value
            return open()
        }
        last = Task {
            _ = try? await opening.value.reply.value
        }
        return Task {
            let stream = await opening.value
            Task {
                do {
                    hear(.opened(try await stream.reply.value))
                } catch {
                    hear(.failed(error))
                }
            }
            for await message in stream.messages {
                if let progress = message.decoded(as: Progress.self) {
                    hear(.message(progress))
                }
            }
        }
    }

    func close(_ work: @escaping @Sendable () async -> Void) {
        last = Task { [before = last] in
            await before?.value
            await work()
        }
    }
}

extension CoreMessage {
    /// What a message in JSON says; nil for one of another kind.
    func decoded<Value: Decodable>(as type: Value.Type) -> Value? {
        if case .json(let json) = self { try? CoreJSON.decode(type, from: json) } else { nil }
    }
}
