/// `auto` offers betas only to a beta.
public enum UpdateChannel: String, SettingWord {
    case auto, stable, beta
}

/// What an AI agent may do without asking; `ask` asks at the first start.
public enum AiPermissionMode: String, SettingWord {
    case ask, normal, full
}

/// Where the status bar shows the agents' usage limits.
public enum AiUsagePosition: String, SettingWord {
    case left, right, hidden
}

public enum AiUsageProvider: String, SettingWord {
    case claude, codex
}

/// Keep the computer awake: always, while an agent works, or never.
public enum ComputerAwakeMode: String, SettingWord {
    case on, agent, off
}

/// Updates, the server for AI tools, the memory log, notifications, AI agents and keyboard shortcuts.
extension Preferences {
    public static let checkForUpdates = PreferenceKey("checkForUpdates", true)
    public static let updateChannel = PreferenceKey<UpdateChannel>("updateChannel", .auto)
    public static let mcpEnabled = PreferenceKey("mcpEnabled", false)
    public static let cliEnabled = PreferenceKey("cliEnabled", false)
    public static let mcpPort = PreferenceKey("mcpPort", 48731, read: SettingValues.port)
    /// Tools switched away from their default, by name.
    public static let mcpTools = PreferenceKey<[String: Bool]>(
        name: "mcpTools", fallback: [:], read: SettingValues.toolStates,
        write: { .object($0.mapValues(JSONValue.bool)) })
    /// Checked in part 9, which has the list of commands.
    public static let keybindings = PreferenceKey("keybindings", unchecked: .object([:]))
    public static let memoryLogEnabled = PreferenceKey("memoryLogEnabled", false)
    public static let memoryLogIntervalMs = PreferenceKey("memoryLogIntervalMs", 500, in: 100...10_000)
    /// A reading is logged when the total changed by this much.
    public static let memoryLogThresholdMb = PreferenceKey<Double>("memoryLogThresholdMb", 5, in: 0...500)
    /// Only errors pop up.
    public static let notificationsDoNotDisturb = PreferenceKey("notificationsDoNotDisturb", false)
    public static let aiPermissionMode = PreferenceKey<AiPermissionMode>("aiPermissionMode", .ask)
    /// Extra arguments by agent id.
    public static let aiAgentArgs = PreferenceKey<[String: String]>(
        name: "aiAgentArgs", fallback: [:], read: SettingValues.agentArguments,
        write: { .object($0.mapValues(JSONValue.string)) })
    /// The agent started last; empty before any.
    public static let aiDefaultAgent = PreferenceKey("aiDefaultAgent", "") { json in
        json.text.flatMap { SettingValues.isAgentId($0) ? $0 : nil }
    }
    /// Folders of the main checkout that a new worktree links to.
    public static let aiWorktreeLinks = PreferenceKey<[String]>(
        name: "aiWorktreeLinks", fallback: ["node_modules"], read: SettingValues.worktreeLinks,
        write: { .texts($0) })
    public static let aiUsagePosition = PreferenceKey<AiUsagePosition>("aiUsagePosition", .hidden)
    public static let aiUsageHidden = PreferenceKey<[AiUsageProvider]>(
        name: "aiUsageHidden", fallback: [],
        read: { json in
            let hidden = json.texts
            return AiUsageProvider.allCases.filter { hidden.contains($0.rawValue) }
        },
        write: { .texts($0.map(\.rawValue)) })
    public static let computerAwakeMode = PreferenceKey<ComputerAwakeMode>("computerAwakeMode", .off)
    /// Checked in part 58, which has the agents.
    public static let aiAgentCommands = PreferenceKey("aiAgentCommands", unchecked: .object([:]))

    static let toolsKeys: [any PreferenceEntry] = [
        checkForUpdates, updateChannel, mcpEnabled, cliEnabled, mcpPort, mcpTools, keybindings, memoryLogEnabled,
        memoryLogIntervalMs, memoryLogThresholdMb, notificationsDoNotDisturb, aiPermissionMode, aiAgentArgs,
        aiDefaultAgent, aiWorktreeLinks, aiUsagePosition, aiUsageHidden, computerAwakeMode, aiAgentCommands,
    ]
}
