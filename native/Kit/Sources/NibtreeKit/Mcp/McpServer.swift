import Observation

/// Keeps the core's MCP server as the settings want it (`mcpStore.configure` in `src/lib/mcp/mcpStore.svelte.ts`).
/// There is one for the app, told by every window: one for each window would start the server several times.
@MainActor
@Observable
public final class McpServer {
    /// What the core said last.
    public private(set) var status: McpStatus?
    /// Why the core could not be asked.
    public private(set) var problem: String?

    /// The settings that matter to it.
    private struct Wanted: Equatable {
        let isEnabled: Bool
        let isCliEnabled: Bool
        let port: Int
        let toolStates: [String: Bool]

        init(_ preferences: Preferences) {
            isEnabled = preferences[Preferences.mcpEnabled]
            isCliEnabled = preferences[Preferences.cliEnabled]
            port = preferences[Preferences.mcpPort]
            toolStates = preferences[Preferences.mcpTools]
        }
    }

    private let client: CoreClient
    /// The tools that windows answer. The core hears of them before the server starts, so that nobody lists it without.
    private let tools: [McpUiTool]
    @ObservationIgnored private var areToolsKnown = false
    @ObservationIgnored private var wanted: Wanted?
    @ObservationIgnored private var sent: Wanted?
    @ObservationIgnored private var sending: Task<Void, Never>?

    public init(client: CoreClient, tools: [McpTool] = []) {
        self.client = client
        self.tools = tools.map(\.definition)
    }

    /// A window read its settings, or they changed. Settings that could not be read are only the defaults, which would
    /// switch a running server off, so they are left alone.
    public func use(_ settings: SettingsStore) {
        guard settings.isLoaded, settings.loadErrors[.settings] == nil else {
            return
        }
        use(settings.preferences)
    }

    /// One call after the other: of what changes while one runs, only the newest is sent after it.
    func use(_ preferences: Preferences) {
        wanted = Wanted(preferences)
        guard sending == nil, wanted != sent else {
            return
        }
        sending = Task {
            while let next = wanted, next != sent {
                await send(next)
            }
            sending = nil
        }
    }

    private func send(_ next: Wanted) async {
        sent = next
        await registerTools()
        do {
            status = try await client.mcpConfigure(
                enabled: next.isEnabled, cliEnabled: next.isCliEnabled, port: next.port, toolStates: next.toolStates)
            problem = nil
        } catch {
            problem = WorkspaceStore.message(error)
            // Sent again with the next news of a window, but not in a circle.
            sent = nil
            if wanted == next {
                wanted = nil
            }
        }
    }

    private func registerTools() async {
        guard !areToolsKnown, !tools.isEmpty else {
            return
        }
        // The core keeps the ones that fit, also when it refuses others.
        try? await client.mcpRegisterUiTools(tools)
        areToolsKnown = true
    }

    /// Returns when nothing is on its way to the core.
    public func finish() async {
        await sending?.value
    }
}
