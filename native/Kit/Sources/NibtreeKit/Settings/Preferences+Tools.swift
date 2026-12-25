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
    public static let checkForUpdates = SettingKey("checkForUpdates", true)
    public static let updateChannel = SettingKey<UpdateChannel>("updateChannel", .auto)
    public static let mcpEnabled = SettingKey("mcpEnabled", false)
    public static let cliEnabled = SettingKey("cliEnabled", false)
    public static let mcpPort = SettingKey("mcpPort", 48731, read: SettingValues.port)
    /// Tools switched away from their default, by name.
    public static let mcpTools = SettingKey<[String: Bool]>(
        name: "mcpTools", fallback: [:], read: SettingValues.toolStates,
        write: { .object($0.mapValues(JSONValue.bool)) })
    /// The keys someone gave to commands.
    public static let keybindings = SettingKey<CustomKeys>(
        name: "keybindings", fallback: [:], read: ShortcutSettings.pick, write: ShortcutSettings.json)
    public static let memoryLogEnabled = SettingKey("memoryLogEnabled", false)
    public static let memoryLogIntervalMs = SettingKey("memoryLogIntervalMs", 500, in: 100...10_000)
    /// A reading is logged when the total changed by this much.
    public static let memoryLogThresholdMb = SettingKey<Double>("memoryLogThresholdMb", 5, in: 0...500)
    /// Only errors pop up.
    public static let notificationsDoNotDisturb = SettingKey("notificationsDoNotDisturb", false)
    public static let aiPermissionMode = SettingKey<AiPermissionMode>("aiPermissionMode", .ask)
    /// Extra arguments by agent id.
    public static let aiAgentArgs = SettingKey<[String: String]>(
        name: "aiAgentArgs", fallback: [:], read: SettingValues.agentArguments,
        write: { .object($0.mapValues(JSONValue.string)) })
    /// The agent started last; empty before any.
    public static let aiDefaultAgent = SettingKey("aiDefaultAgent", "") { json in
        json.text.flatMap { SettingValues.isAgentId($0) ? $0 : nil }
    }
    /// Folders of the main checkout that a new worktree links to.
    public static let aiWorktreeLinks = SettingKey<[String]>(
        name: "aiWorktreeLinks", fallback: ["node_modules"], read: SettingValues.worktreeLinks,
        write: { .texts($0) })
    public static let aiUsagePosition = SettingKey<AiUsagePosition>("aiUsagePosition", .hidden)
    public static let aiUsageHidden = SettingKey<[AiUsageProvider]>(
        name: "aiUsageHidden", fallback: [],
        read: { json in
            let hidden = json.texts
            return AiUsageProvider.allCases.filter { hidden.contains($0.rawValue) }
        },
        write: { .texts($0.map(\.rawValue)) })
    public static let computerAwakeMode = SettingKey<ComputerAwakeMode>("computerAwakeMode", .off)
    /// Checked in part 58, which has the agents.
    public static let aiAgentCommands = SettingKey("aiAgentCommands", unchecked: .object([:]))

    static let toolsKeys: [any SettingEntry] = [
        checkForUpdates, updateChannel, mcpEnabled, cliEnabled, mcpPort, mcpTools, keybindings, memoryLogEnabled,
        memoryLogIntervalMs, memoryLogThresholdMb, notificationsDoNotDisturb, aiPermissionMode, aiAgentArgs,
        aiDefaultAgent, aiWorktreeLinks, aiUsagePosition, aiUsageHidden, computerAwakeMode, aiAgentCommands,
    ]
}
