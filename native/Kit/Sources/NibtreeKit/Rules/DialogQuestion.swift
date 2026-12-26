/// Yes or no (`ConfirmOptions` in `src/lib/ui/dialog.svelte.ts`).
public struct ConfirmQuestion: Sendable {
    public var title: String
    public var message: String
    public var confirmLabel: String
    public var cancelLabel: String
    /// It cannot be undone: the confirm button is red.
    public var isDanger: Bool

    public init(
        title: String, message: String = "", confirmLabel: String = "OK", cancelLabel: String = "Cancel",
        isDanger: Bool = false
    ) {
        self.title = title
        self.message = message
        self.confirmLabel = confirmLabel
        self.cancelLabel = cancelLabel
        self.isDanger = isDanger
    }
}

/// A text to type (`PromptOptions`).
public struct PromptQuestion: Sendable {
    /// A box to check under the text, "Checkout branch" for example.
    public struct Checkbox: Sendable {
        public let label: String
        public let isChecked: Bool

        public init(label: String, isChecked: Bool) {
            self.label = label
            self.isChecked = isChecked
        }
    }

    /// A second text of several lines that may stay empty, a tag's message for example.
    public struct SecondField: Sendable {
        public let label: String
        public let placeholder: String
        public let initial: String

        public init(label: String, placeholder: String = "", initial: String = "") {
            self.label = label
            self.placeholder = placeholder
            self.initial = initial
        }
    }

    public var title: String
    public var label: String
    public var initial: String
    /// The part of `initial` that is selected at first, in UTF-16 units: a file's name without its extension. All of
    /// it when nil.
    public var selection: Range<Int>?
    public var placeholder: String
    public var confirmLabel: String
    public var checkbox: Checkbox?
    public var secondField: SecondField?
    /// What is wrong with a text; nil when it is fine.
    public var validate: @MainActor @Sendable (String) -> String?

    public init(
        title: String, label: String = "", initial: String = "", selection: Range<Int>? = nil,
        placeholder: String = "", confirmLabel: String = "OK", checkbox: Checkbox? = nil,
        secondField: SecondField? = nil, validate: @escaping @MainActor @Sendable (String) -> String? = { _ in nil }
    ) {
        self.title = title
        self.label = label
        self.initial = initial
        self.selection = selection
        self.placeholder = placeholder
        self.confirmLabel = confirmLabel
        self.checkbox = checkbox
        self.secondField = secondField
        self.validate = validate
    }

    /// What is typed in it so far.
    public var draft: PromptAnswer {
        PromptAnswer(
            text: initial, isChecked: checkbox?.isChecked ?? false, secondText: secondField?.initial ?? "")
    }

    /// What to say under the field; an empty text says nothing yet.
    @MainActor
    public func problem(with draft: PromptAnswer) -> String? {
        draft.text.isEmpty ? nil : validate(draft.text)
    }

    /// The answer, without spaces around the texts; nil while it cannot be given.
    @MainActor
    public func answer(from draft: PromptAnswer) -> PromptAnswer? {
        let text = SettingValues.trimmed(draft.text)
        guard !text.isEmpty, validate(draft.text) == nil else {
            return nil
        }
        return PromptAnswer(
            text: text, isChecked: draft.isChecked, secondText: SettingValues.trimmed(draft.secondText))
    }
}

public struct PromptAnswer: Hashable, Sendable {
    public var text: String
    public var isChecked: Bool
    /// The second field's; empty without one.
    public var secondText: String

    public init(text: String, isChecked: Bool = false, secondText: String = "") {
        self.text = text
        self.isChecked = isChecked
        self.secondText = secondText
    }
}

/// One of a few answers, each with a line that explains it (`ChooseOptions`).
public struct ChooseQuestion: Sendable {
    public struct Choice: Hashable, Sendable {
        public let value: String
        public let label: String
        public let description: String?
        public let isDanger: Bool

        public init(value: String, label: String, description: String? = nil, isDanger: Bool = false) {
            self.value = value
            self.label = label
            self.description = description
            self.isDanger = isDanger
        }
    }

    public var title: String
    public var message: String
    public var choices: [Choice]

    public init(title: String, message: String = "", choices: [Choice]) {
        self.title = title
        self.message = message
        self.choices = choices
    }
}

/// One line of a list that can be filtered (`PickOptions`).
public struct PickQuestion: Sendable {
    public var title: String
    public var placeholder: String
    public var items: [PickChoice]
    /// Shown when nothing matches the filter.
    public var emptyText: String

    public init(
        title: String, placeholder: String = "Type to filter", items: [PickChoice],
        emptyText: String = "Nothing matches"
    ) {
        self.title = title
        self.placeholder = placeholder
        self.items = items
        self.emptyText = emptyText
    }
}
