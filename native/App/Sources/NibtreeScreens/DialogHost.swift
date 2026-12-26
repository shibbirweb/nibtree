import NibtreeKit
import NibtreeUI
import SwiftUI

/// Shows the question of a window's `WindowDialogs`, one at a time (`src/lib/ui/DialogHost.svelte`). Escape cancels and
/// Return confirms.
struct DialogHost: View {
    let dialogs: WindowDialogs
    /// For a picture: no field takes the keyboard, which would show its caret.
    var isStill = false

    var body: some View {
        if let question = dialogs.active {
            dialog(question)
                // The next question starts anew.
                .id(question.id)
        }
    }

    @ViewBuilder
    private func dialog(_ question: WindowDialogs.Question) -> some View {
        let isOpen: Binding<Bool> = Binding {
            dialogs.active?.id == question.id
        } set: { isOpen in
            if !isOpen {
                dialogs.answer(question.id, with: nil)
            }
        }
        let answer: (WindowDialogs.Answer?) -> Void = { dialogs.answer(question.id, with: $0) }
        switch question.kind {
        case .confirm(let confirm): ConfirmDialog(question: confirm, isOpen: isOpen, answer: answer)
        case .prompt(let prompt):
            PromptDialog(
                question: prompt, isOpen: isOpen, isStill: isStill, typed: dialogs.typedByScene, answer: answer)
        case .choose(let choose): ChooseDialog(question: choose, isOpen: isOpen, answer: answer)
        case .pick(let pick): PickDialog(question: pick, isOpen: isOpen, answer: answer)
        }
    }
}

private struct ConfirmDialog: View {
    let question: ConfirmQuestion
    let isOpen: Binding<Bool>
    let answer: (WindowDialogs.Answer?) -> Void

    var body: some View {
        NDialog(open: isOpen, title: question.title, onsubmit: { answer(.confirmed) }) {
            if !question.message.isEmpty {
                NText(question.message, selectable: true)
            }
        } actions: {
            NButton(question.cancelLabel) { answer(nil) }
            NButton(question.confirmLabel, variant: question.isDanger ? .dangerPrimary : .primary) {
                answer(.confirmed)
            }
        }
        .submitsOnReturn()
    }
}

private struct PromptDialog: View {
    let question: PromptQuestion
    let isOpen: Binding<Bool>
    let isStill: Bool
    /// What a scene types.
    let typed: String?
    let answer: (WindowDialogs.Answer?) -> Void
    @State private var draft: PromptAnswer

    init(
        question: PromptQuestion, isOpen: Binding<Bool>, isStill: Bool, typed: String?,
        answer: @escaping (WindowDialogs.Answer?) -> Void
    ) {
        self.question = question
        self.isOpen = isOpen
        self.isStill = isStill
        self.typed = typed
        self.answer = answer
        _draft = State(initialValue: question.draft)
    }

    var body: some View {
        NDialog(open: isOpen, title: question.title, enterSubmits: true, onsubmit: { submit() }) {
            NField(label: question.label, error: question.problem(with: draft)) {
                NInput(
                    value: $draft.text, width: .fill, placeholder: question.placeholder,
                    label: question.label.isEmpty ? question.title : question.label, autofocus: !isStill
                )
                .selecting(question.selection)
            }
            if let second = question.secondField {
                NField(label: second.label) {
                    NTextArea(value: $draft.secondText, placeholder: second.placeholder)
                        .accessibilityLabel(second.label)
                }
            }
            if let checkbox = question.checkbox {
                NCheckbox(checked: $draft.isChecked, label: checkbox.label)
            }
        } actions: {
            NButton("Cancel") { answer(nil) }
            NButton(
                question.confirmLabel, variant: .primary, disabled: question.answer(from: draft) == nil,
                action: { submit() })
        }
        .onChange(of: typed, initial: true) { _, text in
            if let text {
                draft.text = text
            }
        }
    }

    private func submit() {
        if let typed = question.answer(from: draft) {
            answer(.typed(typed))
        }
    }
}

private struct ChooseDialog: View {
    let question: ChooseQuestion
    let isOpen: Binding<Bool>
    let answer: (WindowDialogs.Answer?) -> Void

    var body: some View {
        NDialog(open: isOpen, title: question.title) {
            if !question.message.isEmpty {
                NText(question.message, selectable: true)
            }
            NChoiceList(
                choices: question.choices.map { choice in
                    NChoice(
                        value: choice.value, label: choice.label, description: choice.description,
                        danger: choice.isDanger)
                },
                label: question.title, onPick: { answer(.value($0)) })
        } actions: {
            NButton("Cancel") { answer(nil) }
        }
    }
}

private struct PickDialog: View {
    let question: PickQuestion
    let isOpen: Binding<Bool>
    let answer: (WindowDialogs.Answer?) -> Void

    var body: some View {
        NDialog(open: isOpen, title: question.title) {
            NPickList(
                items: question.items.map { item in
                    NPickItem(
                        value: item.value, label: item.label, description: item.description, group: item.group,
                        pinned: item.isPinned)
                },
                label: question.title, placeholder: question.placeholder, emptyText: question.emptyText,
                onPick: { answer(.value($0)) }, onCancel: { answer(nil) })
        } actions: {
            NButton("Cancel") { answer(nil) }
        }
    }
}
