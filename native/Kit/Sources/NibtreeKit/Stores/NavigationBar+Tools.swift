/// What the tools of the MCP server and the scenes ask of the Navigation Bar.
extension NavigationBar {
    /// What its open list shows.
    public var details: [String: JSONValue] {
        let row = entries.indices.contains(selected) ? entries[selected].name.text : ""
        return [
            "path": .string(crumbs.map(\.name).joined(separator: "/")), "listed": .string(listedName),
            "typed": .string(query), "rows": .count(entries.count), "selected": .string(row),
            "message": .string([message, note].filter { !$0.isEmpty }.joined(separator: ". ")),
        ]
    }

    /// Does a scene's `openPopup` with `navigationBar`: false while there is nothing to open it over.
    public func open(typing text: String) -> Bool {
        jump()
        guard isOpen, !isLoading else {
            return false
        }
        query = text
        return true
    }

    /// What a picture still waits for, in words, or nil.
    public var unfinished: String? { isLoading ? "the folder \(listedName)" : nil }

    /// To find a scene's `waitFor`.
    public var shownWords: [String] { entries.map(\.name.text) }
}
