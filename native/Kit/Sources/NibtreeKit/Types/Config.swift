// The settings files and what a window changes in them (src-tauri/src/config.rs).

/// A file in the settings folder: preferences, or recent folders and layout.
public enum ConfigName: String, Codable, Sendable {
    case settings
    case state
}

/// One value set at a path of keys; null is a value too.
public struct ConfigPatchSet: Codable, Hashable, Sendable {
    public let path: [String]
    public let value: JSONValue

    public init(path: [String], value: JSONValue) {
        self.path = path
        self.value = value
    }
}

/// What one window changed in a file since it last wrote or heard of it. Removals are applied first.
public struct ConfigPatch: Codable, Hashable, Sendable {
    public let set: [ConfigPatchSet]
    public let remove: [[String]]

    public init(set: [ConfigPatchSet] = [], remove: [[String]] = []) {
        self.set = set
        self.remove = remove
    }
}

/// The event `config-changed`: what another window changed.
public struct ConfigChangedEvent: Codable, Hashable, Sendable {
    public static let name = "config-changed"

    public let configName: ConfigName
    public let patch: ConfigPatch
}

/// The operating system, for the text of a bug report.
public struct OsInfo: Codable, Hashable, Sendable {
    /// "macOS", or the name of the Linux distribution.
    public let name: String
    public let version: String?
}
