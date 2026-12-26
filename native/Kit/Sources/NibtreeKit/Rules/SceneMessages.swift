/// A message of a scene (`PictureScene.Step.notify`).
public struct SceneNote: Decodable, Hashable, Sendable {
    public let kind: NotificationKind
    public let title: String
    public let detail: String?
    public let source: String?
    /// How long ago it came; now without it.
    public let minutesAgo: Int?

    /// Seconds more than the whole minutes, so that a picture taken a moment later still says the same: the app's
    /// clock may be 30 seconds behind.
    public static let margin = 35.0
}

/// A question of a scene that is still open in its picture (`PictureScene.Step.confirm`).
public struct SceneConfirm: Decodable, Hashable, Sendable {
    public let title: String
    public let message: String
    public let confirmLabel: String
    public let danger: Bool

    public var question: ConfirmQuestion {
        ConfirmQuestion(title: title, message: message, confirmLabel: confirmLabel, isDanger: danger)
    }
}

/// The same with a text to type (`PictureScene.Step.prompt`).
public struct ScenePrompt: Decodable, Hashable, Sendable {
    public let title: String
    public let label: String
    public let initial: String
    public let confirmLabel: String
    /// The label of the second field and of the box, which is checked.
    public let secondLabel: String
    public let checkbox: String

    public var question: PromptQuestion {
        PromptQuestion(
            title: title, label: label, initial: initial, confirmLabel: confirmLabel,
            checkbox: PromptQuestion.Checkbox(label: checkbox, isChecked: true),
            secondField: PromptQuestion.SecondField(label: secondLabel))
    }
}
