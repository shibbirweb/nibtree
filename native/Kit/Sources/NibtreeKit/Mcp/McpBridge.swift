/// Answers the calls of a window's tools (`src/lib/mcp/bridge.ts`), each of them once and always: the core would wait
/// half a minute for one that is forgotten. A call that takes long does not hold up the next one.
@MainActor
public final class McpBridge {
    static let closedText = "The window closed"

    private let window: McpWindow
    private let tools: [String: McpTool]
    /// The calls without an answer, and what works on them.
    private var waiting: [Int: Task<Void, Never>] = [:]
    private var isClosed = false

    public init(window: McpWindow, tools: [McpTool] = McpTools.all) {
        self.window = window
        self.tools = Dictionary(tools.map { ($0.name, $0) }) { first, _ in first }
    }

    /// Takes an event of the core that is a call, and leaves the others.
    public func hear(_ event: CoreEvent) {
        guard event.name == McpUiRequest.name, let request = try? event.payload(as: McpUiRequest.self) else {
            return
        }
        // A call that names no window goes to all of them, and one acts on it.
        guard !event.isForAll || window.isFirst(), waiting[request.requestId] == nil else {
            return
        }
        guard !isClosed else {
            send(McpUiResult(ok: false, text: Self.closedText), to: request.requestId)
            return
        }
        waiting[request.requestId] = Task {
            answer(request.requestId, await result(of: request))
        }
    }

    /// The window closes: whoever waits is told.
    public func close() {
        isClosed = true
        for (requestId, work) in waiting {
            work.cancel()
            answer(requestId, McpUiResult(ok: false, text: Self.closedText))
        }
    }

    private func result(of request: McpUiRequest) async -> McpUiResult {
        guard let tool = request.tool.flatMap({ tools[$0] }) else {
            return McpUiResult(ok: false, text: "Unknown UI tool \"\(request.tool ?? "")\"")
        }
        do {
            let found = try await tool.work(window, McpArguments(request.arguments))
            return McpUiResult(ok: true, text: found.readable, structured: found)
        } catch let problem as McpToolError {
            return McpUiResult(ok: false, text: problem.message)
        } catch {
            return McpUiResult(ok: false, text: WorkspaceStore.message(error))
        }
    }

    /// Whoever takes a call out answers it, so it is answered only once.
    private func answer(_ requestId: Int, _ result: McpUiResult) {
        if waiting.removeValue(forKey: requestId) != nil {
            send(result, to: requestId)
        }
    }

    private func send(_ result: McpUiResult, to requestId: Int) {
        Task { [client = window.workspace.client] in
            // Without the core nobody waits anymore.
            try? await client.mcpUiRespond(requestId: requestId, result: result)
        }
    }
}
