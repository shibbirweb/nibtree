import Testing

@testable import NibtreeKit

@MainActor
@Suite("Window dialogs", .timeLimit(.minutes(1)))
struct WindowDialogsTests {
    private let delete = ConfirmQuestion(title: "Delete?", isDanger: true)
    private let name = PromptQuestion(title: "New Branch", initial: "feature")

    @Test("two asked at once are shown one after the other, and each gets its own answer")
    func line() async throws {
        let dialogs = WindowDialogs()
        let first = Task { await dialogs.confirm(delete) }
        #expect(await eventually { dialogs.active?.title == "Delete?" })
        let second = Task { await dialogs.prompt(name) }
        try await Task.sleep(for: .milliseconds(20))
        let shown = try #require(dialogs.active)
        #expect(shown.title == "Delete?")
        dialogs.answer(shown.id, with: .confirmed)
        // A double click answers no other question.
        dialogs.answer(shown.id, with: nil)
        #expect(await first.value)
        #expect(await eventually { dialogs.active?.title == "New Branch" })
        let next = try #require(dialogs.active)
        dialogs.answer(next.id, with: .typed(PromptAnswer(text: "fix")))
        #expect(await second.value == PromptAnswer(text: "fix"))
        #expect(dialogs.active == nil)
    }

    @Test("cancelled: no, or nothing")
    func cancelled() async throws {
        let dialogs = WindowDialogs()
        let answers = Task {
            let isConfirmed = await dialogs.confirm(delete)
            let typed = await dialogs.prompt(name)
            let chosen = await dialogs.choose(ChooseQuestion(title: "How?", choices: []))
            let picked = await dialogs.pick(PickQuestion(title: "Which?", items: []))
            return (isConfirmed, typed, chosen, picked)
        }
        for title in ["Delete?", "New Branch", "How?", "Which?"] {
            #expect(await eventually { dialogs.active?.title == title })
            dialogs.answer(try #require(dialogs.active).id, with: nil)
        }
        let (isConfirmed, typed, chosen, picked) = await answers.value
        #expect(!isConfirmed)
        #expect(typed == nil)
        #expect(chosen == nil)
        #expect(picked == nil)
    }

    @Test("a choice and a pick answer with their value")
    func values() async throws {
        let dialogs = WindowDialogs()
        let choice = Task { await dialogs.choose(ChooseQuestion(title: "How?", choices: [])) }
        #expect(await eventually { dialogs.active != nil })
        dialogs.answer(try #require(dialogs.active).id, with: .value("keep"))
        #expect(await choice.value == "keep")
        let pick = Task { await dialogs.pick(PickQuestion(title: "Which?", items: [])) }
        #expect(await eventually { dialogs.active != nil })
        dialogs.answer(try #require(dialogs.active).id, with: .value("/a"))
        #expect(await pick.value == "/a")
    }

    @Test("a window that closes answers all that wait, and whoever asks later")
    func closed() async {
        let dialogs = WindowDialogs()
        let first = Task { await dialogs.confirm(delete) }
        let second = Task { await dialogs.prompt(name) }
        #expect(await eventually { dialogs.active != nil })
        dialogs.close()
        #expect(await first.value == false)
        #expect(await second.value == nil)
        #expect(await dialogs.confirm(delete) == false)
        #expect(dialogs.active == nil)
        dialogs.close()
    }

    @Test("whoever is cancelled while asking gets no answer, and the next question shows")
    func cancelledTask() async {
        let dialogs = WindowDialogs()
        let first = Task { await dialogs.confirm(delete) }
        #expect(await eventually { dialogs.active != nil })
        let second = Task { await dialogs.prompt(name) }
        first.cancel()
        #expect(await first.value == false)
        #expect(await eventually { dialogs.active?.title == "New Branch" })
        second.cancel()
        #expect(await second.value == nil)
        #expect(dialogs.active == nil)
        // Cancelled before it asks.
        let third = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await dialogs.confirm(delete)
        }
        #expect(await third.value == false)
        #expect(dialogs.active == nil)
    }

    @Test("a prompt takes a text that is not empty and passes its check, without the spaces around it")
    func prompts() {
        let question = PromptQuestion(
            title: "Rename", initial: "a.txt", checkbox: PromptQuestion.Checkbox(label: "Push", isChecked: true),
            secondField: PromptQuestion.SecondField(label: "Message", initial: " é "),
            validate: { $0.contains("/") ? "No slashes" : nil })
        var draft = question.draft
        #expect(question.answer(from: draft) == PromptAnswer(text: "a.txt", isChecked: true, secondText: "é"))
        draft.text = "  "
        #expect(question.answer(from: draft) == nil)
        #expect(question.problem(with: draft) == nil)
        draft.text = "a/b"
        #expect(question.answer(from: draft) == nil)
        #expect(question.problem(with: draft) == "No slashes")
        draft.text = ""
        #expect(question.problem(with: draft) == nil)
        #expect(name.draft == PromptAnswer(text: "feature"))
    }
}
