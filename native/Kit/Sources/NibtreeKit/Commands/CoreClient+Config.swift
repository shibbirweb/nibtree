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
}
