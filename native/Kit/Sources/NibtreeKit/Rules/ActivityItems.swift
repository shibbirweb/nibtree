/// What the icons of the activity bars tell of the window (`src/lib/views/activityItems.svelte.ts`). What a later part
/// brings says until then that there is nothing.
public struct ActivityInputs: Equatable, Sendable {
    public var layout = ActivityLayout.usual
    public var shownPanels: Set<SidePanel> = []
    /// Changed files in all repositories, and how many of them have conflicts.
    public var changes = 0
    public var conflicts = 0
    public var isLogShown = false
    public var isTerminalOpen = false
    /// An agent that nobody sees is done or asks something.
    public var isAgentWaiting = false
    public var notifications = 0
    public var unread = 0
    public var hasUnreadError = false
    public var doNotDisturb = false
    /// The keys of the settings that count (`ShortcutSettings.usable`).
    public var custom: CustomKeys = [:]

    public init() {}
}

/// An icon as its bar draws it.
public struct ActivityItem: Hashable, Sendable {
    public enum BadgeTone: String, Sendable {
        case accent, danger, warning
    }

    public let activity: Activity
    /// The icon's name in the design tokens.
    public let icon: String
    /// For VoiceOver.
    public let label: String
    /// The tooltip.
    public let title: String
    public let isActive: Bool
    /// Zero shows none.
    public var badge = 0
    public var badgeTone = BadgeTone.accent
    public var hasDot = false
    /// Its glyph looks big beside the others.
    public var isSmall = false
}

/// A line of the menu of a right click on an icon.
public enum ActivityMenuLine: Hashable, Sendable {
    /// Off for the slot the icon is in.
    case move(ActivitySlot, isEnabled: Bool)
    case separator
    /// Off while every icon is where it started.
    case reset(isEnabled: Bool)

    public var label: String {
        switch self {
        case .move(let slot, _): "Move to \(slot.name)"
        case .separator: ""
        case .reset: "Reset Positions"
        }
    }
}

extension ActivityInputs {
    /// The icons of a slot, from the top.
    public func items(in slot: ActivitySlot) -> [ActivityItem] {
        layout[slot].map { item($0) }
    }

    public func menu(of activity: Activity) -> [ActivityMenuLine] {
        let here = layout.slot(of: activity)
        return ActivitySlot.allCases.map { .move($0, isEnabled: $0 != here) }
            + [.separator, .reset(isEnabled: layout != .usual)]
    }

    public func item(_ activity: Activity) -> ActivityItem {
        let isOn = activity.panel.map { shownPanels.contains($0) } ?? false
        switch activity {
        case .changes:
            var item = named(activity, "git-compare", "Changes", .viewChanges, isOn)
            item.badge = changes
            item.badgeTone = conflicts > 0 ? .danger : .accent
            return item
        case .branches:
            return named(activity, "branch", "Branches and Stashes", .viewBranches, isOn)
        case .log:
            return named(activity, "history", "Log", .viewLog, isLogShown, title: "Log: commit history and graph")
        case .scripts:
            return ActivityItem(
                activity: activity, icon: "play", label: "Scripts",
                title: isOn
                    ? "Scripts, click to hide" : "Scripts: run npm, Composer, Make and other project scripts",
                isActive: isOn, isSmall: true)
        case .terminal:
            return named(activity, "terminal", "Terminal", .viewTerminal, isTerminalOpen)
        case .files:
            return named(activity, "list-tree", "Files", .viewFilesPanel, isOn)
        case .ai:
            var item = named(activity, "bot", "AI Agents", .viewAiPanel, isOn)
            item.hasDot = !isOn && isAgentWaiting
            return item
        case .notifications:
            return ActivityItem(
                activity: activity, icon: doNotDisturb ? "bell-off" : "bell", label: "Notifications",
                title: CommandId.viewNotifications.words(after: bellTitle, custom), isActive: isOn, badge: unread,
                badgeTone: hasUnreadError ? .danger : .warning)
        }
    }

    /// An icon whose tooltip is its name with its keys, and how to hide what it shows.
    private func named(
        _ activity: Activity, _ icon: String, _ label: String, _ command: CommandId, _ isOn: Bool, title: String? = nil
    ) -> ActivityItem {
        ActivityItem(
            activity: activity, icon: icon, label: label,
            title: command.words(after: title ?? label, custom) + (isOn ? ", click to hide" : ""), isActive: isOn)
    }

    /// `bellTitle` in `src/lib/notifications/notificationModel.ts`.
    private var bellTitle: String {
        let summary =
            if unread > 0 {
                "\(unread) unread \(unread == 1 ? "problem" : "problems")"
            } else if notifications > 0 {
                ChangeWords.count(notifications, "notification", "notifications")
            } else {
                "No notifications"
            }
        return doNotDisturb ? "\(summary). Do Not Disturb is on" : summary
    }
}

extension CommandId {
    /// A tooltip with the command's keys: "Files (Cmd+B)" (`withCommandKeys`).
    public func words(after title: String, _ custom: CustomKeys) -> String {
        let command = CommandRegistry.commands.first { $0.id == self }
        return command?.keys(custom).map { "\(title) (\(KeyText.words($0)))" } ?? title
    }
}

extension SidePanel {
    /// The words at the top of the panel. The Files panel is named after what is open.
    public func heading(workspaceName: String?) -> String {
        self == .files ? workspaceName ?? "Files" : ActivityInputs().item(activity).label
    }

    /// The tooltip of its Hide button.
    public func hideTitle(_ custom: CustomKeys) -> String {
        switch self {
        case .files: "Hide files"
        case .changes, .branches, .scripts: CommandId.viewSidebar.words(after: "Hide", custom)
        case .ai: CommandId.viewAiPanel.words(after: "Hide", custom)
        case .notifications: CommandId.viewNotifications.words(after: "Hide", custom)
        }
    }

    /// What VoiceOver calls the edge that is dragged (`RIGHT_LABELS` in `Workspace.svelte`).
    public var resizeLabel: String {
        self == .ai ? "Resize AI sidebar" : "Resize \(rawValue) sidebar"
    }
}
