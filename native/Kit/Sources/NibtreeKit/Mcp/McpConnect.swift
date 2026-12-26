/// What Settings > Automation gives for connecting other tools (`src/lib/mcp/connect.ts`). The names are this app's
/// own, so that one tool can use both apps at once.
public enum McpConnect {
    public static let serverName = "nibtree-native"
    private static let command = "nibtree-native cli"

    public struct Example: Equatable, Sendable {
        public let command: String
        public let hint: String
    }

    /// The line that puts `~/.local/bin` on the path, for `~/.zshrc`.
    public static let localBinPathLine = #"export PATH="$HOME/.local/bin:$PATH""#

    public static func claudeCommand(url: String, token: String) -> String {
        "claude mcp add --transport http \(serverName) \(url) --header \"Authorization: Bearer \(token)\""
    }

    /// The block `mcpServers` that most other tools read.
    public static func jsonConfig(url: String, token: String) -> String {
        """
        {
          "mcpServers": {
            "\(serverName)": {
              "type": "http",
              "url": "\(url)",
              "headers": {
                "Authorization": "Bearer \(token)"
              }
            }
          }
        }
        """
    }

    /// Dots in place of the token.
    public static func masked(_ token: String) -> String {
        String(repeating: "\u{2022}", count: min(token.count, 24))
    }

    /// How to start the command line tool: by its name once it is installed on the path, else by a whole path.
    public static func cliPrefix(_ status: McpStatus) -> String {
        if let link = status.cliInstalledPath {
            return status.cliOnPath ? command : "\(quoted(link)) cli"
        }
        let program = status.cliCommand.hasSuffix(" cli") ? String(status.cliCommand.dropLast(4)) : status.cliCommand
        return program.isEmpty ? command : "\(quoted(program)) cli"
    }

    public static func cliExamples(_ prefix: String) -> [Example] {
        [
            Example(command: "\(prefix) status", hint: "Is the app running and the server on?"),
            Example(command: "\(prefix) tools", hint: "Every tool that is on, with its arguments."),
            Example(command: "\(prefix) call get_app_state", hint: "Call one tool; arguments go as name=value."),
            Example(command: "\(prefix) screenshot ~/Desktop/gm.png", hint: "Save a picture of the window."),
        ]
    }

    /// A word for the shell, in quotes when it needs them (`shellQuote` in `src/lib/scripts/scriptsModel.ts`).
    static func quoted(_ word: String) -> String {
        let isSafe = !word.isEmpty && word.unicodeScalars.allSatisfy { scalar in
            ("a"..."z").contains(scalar) || ("A"..."Z").contains(scalar) || ("0"..."9").contains(scalar)
                || "_@%+=:,./-".unicodeScalars.contains(scalar)
        }
        guard !isSafe else {
            return word
        }
        let parts = word.split(separator: "'", omittingEmptySubsequences: false)
        return "'\(parts.joined(separator: #"'\''"#))'"
    }
}
