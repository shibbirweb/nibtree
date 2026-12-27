/// Asks the core for what matches a text, one question after the other. The core gives up on a question once a newer
/// one is there, and says then that nothing matches. It takes two calls in any order, so the last one could end like
/// that. Only the answer to the text of now counts.
@MainActor
final class QuestionLine<Reply: Sendable> {
    typealias Question = @Sendable () async throws -> Reply

    /// Makes the question for a text when its turn comes; nil when nobody wants to know anymore.
    var question: (_ text: String) -> Question? = { _ in nil }
    /// Takes the answer to a text, and says whether the index behind it was done.
    var take: (_ reply: Reply, _ text: String) -> Bool = { _, _ in true }
    var fail: (any Error) -> Void = { _ in }

    /// While the index grows it is asked again after so long, also when a message is missed.
    private let retryDelay: Duration
    private(set) var text = ""
    /// There is something in the text to ask for.
    private var isWanted = false
    /// Counts the popups that opened and closed.
    private var opening = 0
    private var asking: Task<Void, Never>?
    /// The core works on the question, and there was news of the index meanwhile.
    private var isAsking = false
    private var hasNews = false

    init(retryDelay: Duration) {
        self.retryDelay = retryDelay
    }

    /// `isWanted` is false for a text without anything to look for: then nothing is asked.
    func ask(_ text: String, isWanted: Bool) {
        self.text = text
        self.isWanted = isWanted
        if isWanted {
            send()
        } else if !isAsking {
            asking?.cancel()
        }
    }

    /// Something in the index changed.
    func hearNews() {
        if isWanted {
            send()
        }
    }

    /// Nobody waits for an answer anymore. The next question still waits for the one under way.
    func close() {
        if !isAsking {
            asking?.cancel()
        }
        (isAsking, hasNews, isWanted, text) = (false, false, false, "")
        opening += 1
    }

    private func send() {
        guard !isAsking else {
            hasNews = true
            return
        }
        // It waits for its next turn, or for the answer to a popup that closed.
        asking?.cancel()
        isAsking = true
        asking = Task { [weak self, before = asking, opening = self.opening, retryDelay = self.retryDelay] in
            await before?.value
            while let question = self?.nextQuestion(of: opening) {
                let answer = await question.value
                guard let isSettled = self?.answered(answer, of: opening) else {
                    return
                }
                if isSettled {
                    try? await Task.sleep(for: retryDelay)
                }
                if Task.isCancelled {
                    return
                }
            }
        }
    }

    private typealias Answer = (text: String, found: Result<Reply, any Error>)

    /// The question for what is typed now; nil when there is nothing to ask, or another popup is open.
    private func nextQuestion(of opening: Int) -> Task<Answer, Never>? {
        guard opening == self.opening else {
            return nil
        }
        let text = self.text
        guard isWanted, let question = self.question(text) else {
            isAsking = false
            return nil
        }
        (isAsking, hasNews) = (true, false)
        // Not cancelled with its popup: the core works on it all the same, and the next question waits for that.
        return Task {
            do {
                return (text, .success(try await question()))
            } catch {
                return (text, .failure(error))
            }
        }
    }

    /// Takes an answer. Nil ends the questions; true asks the same again a little later, false something else at once.
    private func answered(_ answer: Answer, of opening: Int) -> Bool? {
        guard opening == self.opening else {
            return nil
        }
        guard isWanted, answer.text == text else {
            return false
        }
        isAsking = false
        switch answer.found {
        case .success(let reply):
            return take(reply, answer.text) && !hasNews ? nil : true
        case .failure(let error):
            fail(error)
            return nil
        }
    }
}
