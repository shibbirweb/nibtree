import Observation

/// The questions of a window (`src/lib/ui/dialog.svelte.ts`); the app's `DialogHost` shows them. Two that are asked at
/// once wait in a line, where the current app drops the first without an answer. A window that closes answers all of
/// them with "cancelled", so nobody waits forever.
@MainActor
@Observable
public final class WindowDialogs {
    public struct Question: Identifiable, Sendable {
        public enum Kind: Sendable {
            case confirm(ConfirmQuestion)
            case prompt(PromptQuestion)
            case choose(ChooseQuestion)
            case pick(PickQuestion)
        }

        public let id: Int
        public let kind: Kind

        public var title: String {
            switch kind {
            case .confirm(let question): question.title
            case .prompt(let question): question.title
            case .choose(let question): question.title
            case .pick(let question): question.title
            }
        }
    }

    public enum Answer: Hashable, Sendable {
        case confirmed
        case typed(PromptAnswer)
        /// What was chosen or picked.
        case value(String)
    }

    private struct Waiting {
        let question: Question
        let answer: CheckedContinuation<Answer?, Never>
    }

    private var line: [Waiting] = []
    /// What a scene of the pictures types into the question on the screen; nobody else sets it.
    public private(set) var typedByScene: String?
    @ObservationIgnored private var lastId = 0
    @ObservationIgnored private var isClosed = false

    public init() {}

    /// The question on the screen.
    public var active: Question? { line.first?.question }

    /// How many were asked so far.
    var askedCount: Int { lastId }

    public func confirm(_ question: ConfirmQuestion) async -> Bool {
        await ask(.confirm(question)) != nil
    }

    /// Nil when it was cancelled, as for the next two.
    public func prompt(_ question: PromptQuestion) async -> PromptAnswer? {
        if case .typed(let answer)? = await ask(.prompt(question)) {
            return answer
        }
        return nil
    }

    /// The value of the answer that was chosen.
    public func choose(_ question: ChooseQuestion) async -> String? {
        value(of: await ask(.choose(question)))
    }

    /// The value of the line that was picked.
    public func pick(_ question: PickQuestion) async -> String? {
        value(of: await ask(.pick(question)))
    }

    private func value(of answer: Answer?) -> String? {
        if case .value(let value)? = answer {
            return value
        }
        return nil
    }

    private func ask(_ kind: Question.Kind) async -> Answer? {
        guard !isClosed else {
            return nil
        }
        lastId += 1
        let question = Question(id: lastId, kind: kind)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(returning: nil)
                    return
                }
                line.append(Waiting(question: question, answer: continuation))
            }
        } onCancel: {
            // Whoever asked does not wait for the answer anymore.
            Task { @MainActor [weak self] in
                self?.answer(question.id, with: nil)
            }
        }
    }

    /// Answers a question, nil for "cancelled". A second answer, a double click for example, does nothing.
    public func answer(_ questionId: Int, with answer: Answer?) {
        guard let index = line.firstIndex(where: { $0.question.id == questionId }) else {
            return
        }
        typedByScene = nil
        line.remove(at: index).answer.resume(returning: answer)
    }

    public func typeForScene(_ text: String) {
        typedByScene = text
    }

    /// The window closes.
    public func close() {
        isClosed = true
        let waiting = line
        line = []
        for one in waiting {
            one.answer.resume(returning: nil)
        }
    }
}
