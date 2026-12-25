extension CoreClient {
    /// A settings file, or nil when there is none yet. Throws when it is not valid JSON: never write over that one.
    public func loadConfig(configName: ConfigName) async throws -> JSONValue? {
        let value: JSONValue = try await call("load_config", ["configName": configName])
        return value == .null ? nil : value
    }

    /// Writes only what the window changed into the file as it is now. The other windows get a `ConfigChangedEvent`.
    public func updateConfig(configName: ConfigName, patch: ConfigPatch, window: String) async throws {
        try await call("update_config", ["configName": configName, "patch": patch], window: window)
    }

    /// Replaces a whole file: only for one that could not be read, which `updateConfig` never writes to.
    public func saveConfig(configName: ConfigName, value: JSONValue) async throws {
        try await call("save_config", ["configName": configName, "value": value])
    }

    /// The path of the settings folder, which may not be there yet.
    public func configDir() async throws -> String {
        try await call("config_dir")
    }

    public func osInfo() async throws -> OsInfo {
        try await call("os_info")
    }
}
