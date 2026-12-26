import Foundation

/// The MCP server and the command line tool, one for the whole app.
extension CoreClient {
    /// Starts, restarts or stops the server: it runs while one of the switches is on. A port that is taken is no error
    /// here, `McpStatus.error` says it.
    @discardableResult
    public func mcpConfigure(
        enabled: Bool, cliEnabled: Bool, port: Int, toolStates: [String: Bool]
    ) async throws -> McpStatus {
        try await call(
            "mcp_configure",
            ["enabled": enabled, "cliEnabled": cliEnabled, "port": port, "toolStates": toolStates])
    }

    public func mcpStatus() async throws -> McpStatus {
        try await call("mcp_status")
    }

    /// Every tool, also the ones that are off.
    public func mcpTools() async throws -> [McpToolInfo] {
        try await call("mcp_tools")
    }

    /// A new token: tools with the old one are refused from now on.
    public func mcpRegenerateToken() async throws -> McpStatus {
        try await call("mcp_regenerate_token")
    }

    /// The last 50 calls, the newest last.
    public func mcpActivity() async throws -> [McpActivity] {
        try await call("mcp_activity")
    }

    /// Links `nibtree-native` in `~/.local/bin` to this app.
    public func cliInstall() async throws -> McpStatus {
        try await call("cli_install")
    }

    /// Removes that link, and never one of something else.
    public func cliUninstall() async throws -> McpStatus {
        try await call("cli_uninstall")
    }

    /// The tools that windows answer. The ones that fit are kept, also when this throws about others.
    public func mcpRegisterUiTools(_ tools: [McpUiTool]) async throws {
        try await call("mcp_register_ui_tools", ["tools": tools])
    }

    /// The answer to an `mcp-ui-request`. One that comes too late is dropped.
    public func mcpUiRespond(requestId: Int, result: McpUiResult) async throws {
        try await call("mcp_ui_respond", ["requestId": requestId, "result": result])
    }

    /// The answer to a `McpPictureRequest`: a PNG.
    public func mcpAnswerPicture(requestId: Int, png: Data) async throws {
        try await call("native_mcp_picture", ["requestId": requestId, "error": nil], bytes: png)
    }

    /// The same when the window could not be drawn.
    public func mcpRefusePicture(requestId: Int, message: String) async throws {
        try await call("native_mcp_picture", ["requestId": requestId, "error": message])
    }
}
