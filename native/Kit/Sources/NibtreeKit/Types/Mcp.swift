// The MCP server and the command line tool (src-tauri/src/mcp/dto.rs, `Mcp...` in src/lib/types.ts).

/// Which switches are on, and whether the server runs.
public struct McpStatus: Codable, Hashable, Sendable {
    /// The switch of the MCP server.
    public let enabled: Bool
    public let cliEnabled: Bool
    public let running: Bool
    public let port: Int
    public let url: String
    /// What every tool that connects must send; nil while both switches are off.
    public let token: String?
    /// Why the server does not run although a switch is on, a port that is taken for example.
    public let error: String?
    /// The program with the command line tool, and " cli".
    public let cliCommand: String
    /// The link to it, when it is this app's.
    public let cliInstalledPath: String?
    /// The folder the link goes to.
    public let cliFolder: String
    public let cliOnPath: Bool
}

/// A tool of the core or of the window.
public struct McpToolInfo: Codable, Hashable, Sendable {
    public enum Kind: CoreWord {
        case backend, ui
        case unknown(String)

        public static let known: [Kind] = [.backend, .ui]

        public var word: String {
            switch self {
            case .backend: "backend"
            case .ui: "ui"
            case .unknown(let word): word
            }
        }
    }

    public let name: String
    public let title: String
    public let description: String
    public let category: String
    public let kind: Kind
    public let readOnly: Bool
    /// It can lose work or run commands.
    public let destructive: Bool
    /// Whether it is on until someone switches it.
    public let defaultEnabled: Bool
    public let enabled: Bool
    public let inputSchema: JSONValue
}

/// A tool that a window answers, as the core is told of it.
public struct McpUiTool: Codable, Hashable, Sendable {
    public let name: String
    public let title: String
    public let description: String
    public let category: String
    public let readOnly: Bool
    public let destructive: Bool
    public let inputSchema: JSONValue

    public init(
        name: String, title: String, description: String, category: String, readOnly: Bool = false,
        destructive: Bool = false, inputSchema: JSONValue
    ) {
        self.name = name
        self.title = title
        self.description = description
        self.category = category
        self.readOnly = readOnly
        self.destructive = destructive
        self.inputSchema = inputSchema
    }
}

/// A window's answer to one of its tools.
public struct McpUiResult: Codable, Hashable, Sendable {
    public let ok: Bool
    public let text: String
    public let structured: JSONValue?
    public let imagePngBase64: String?

    public init(ok: Bool, text: String, structured: JSONValue? = nil, imagePngBase64: String? = nil) {
        self.ok = ok
        self.text = text
        self.structured = structured
        self.imagePngBase64 = imagePngBase64
    }
}

/// A call that ended; also the payload of the event `mcp-activity`.
public struct McpActivity: Codable, Hashable, Sendable {
    public static let eventName = "mcp-activity"

    public enum Client: CoreWord {
        case mcp, cli
        case unknown(String)

        public static let known: [Client] = [.mcp, .cli]

        public var word: String {
            switch self {
            case .mcp: "mcp"
            case .cli: "cli"
            case .unknown(let word): word
            }
        }
    }

    public let tool: String
    /// Milliseconds since 1970.
    public let at: Int
    public let durationMs: Int
    public let ok: Bool
    public let error: String?
    public let client: Client
}

/// The event `mcp-ui-request`: a call of a tool that a window answers.
public struct McpUiRequest: Codable, Hashable, Sendable {
    public static let name = "mcp-ui-request"

    public let requestId: Int
    public let tool: String?
    public let arguments: JSONValue?
}

/// The event `mcp-picture-request`: a tool wants a picture of this window.
public struct McpPictureRequest: Codable, Hashable, Sendable {
    public static let name = "mcp-picture-request"

    public let requestId: Int
}

/// The event `mcp-open-folder`: a tool cloned a repository, and this window should show it.
public struct McpOpenFolderRequest: Codable, Hashable, Sendable {
    public static let name = "mcp-open-folder"

    public enum Mode: CoreWord {
        /// In place of the window's folders.
        case window
        /// Added to them.
        case workspace
        case unknown(String)

        public static let known: [Mode] = [.window, .workspace]

        public var word: String {
            switch self {
            case .window: "window"
            case .workspace: "workspace"
            case .unknown(let word): word
            }
        }
    }

    public let folderPath: String
    public let mode: Mode
}
