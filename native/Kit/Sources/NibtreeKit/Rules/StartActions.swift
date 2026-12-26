/// What the editor area offers while nothing is open in it (`src/lib/views/EmptyMain.svelte`).
public struct StartAction: Hashable, Sendable {
    public enum Icon: Hashable, Sendable {
        case changes, log, files, file, search, navigation
    }

    public let icon: Icon
    public let label: String
    /// Nil for the Files panel, which only opens.
    public let command: CommandId?
    /// "Shift+Cmd+G", or nothing.
    public let keys: String?

    /// `custom` are the keys someone changed.
    public static func all(_ custom: CustomKeys) -> [StartAction] {
        let action = { (icon: Icon, label: String, command: CommandId) in
            let spec = CommandRegistry.commands.first { $0.id == command }
            return StartAction(
                icon: icon, label: label, command: command, keys: spec?.keys(custom).map { KeyText.words($0) })
        }
        return [
            action(.changes, "Review changes", .viewChanges), action(.log, "Show the Log", .viewLog),
            StartAction(icon: .files, label: "Open a file from the Files panel", command: nil, keys: nil),
            action(.file, "Go to File", .editGoToFile),
            // Pressing Shift twice is no key of the menu bar.
            StartAction(
                icon: .search, label: "Search Everywhere", command: .editSearchEverywhere, keys: "\u{21E7} \u{21E7}"),
            action(.navigation, "Navigation Bar", .editNavigationBar),
        ]
    }
}
