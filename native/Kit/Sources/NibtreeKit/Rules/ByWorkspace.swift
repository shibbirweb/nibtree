/// What `state.json` keeps of a workspace.
protocol SavedForWorkspace: Equatable, Sendable {
    /// Nil when nothing in it can be used.
    init?(reading json: JSONValue?)
    var json: JSONValue { get }
    var isEmpty: Bool { get }
}

/// The same thing of each workspace that was open last, by the workspace's id. What of one cannot be read is left out,
/// and the others stay.
struct ByWorkspace<Value: SavedForWorkspace>: Equatable, Sendable {
    static var mostWorkspaces: Int { 30 }

    /// The one saved last is the last.
    private(set) var order: [String] = []
    private var values: [String: Value] = [:]

    subscript(workspaceId: String) -> Value? { values[workspaceId] }

    init() {}

    /// The core sorts a file's keys, so the order of a file is the one of the names. Whoever holds the last order puts
    /// it back with `keepOrder`.
    init(reading json: JSONValue?) {
        let known = (json?.fields ?? [:]).filter { !$0.key.isEmpty && $0.key.utf16.count <= 4 * TabSession.longestPath }
        let read = known.compactMapValues { Value(reading: $0) }
        order = Array(read.keys.sorted().suffix(Self.mostWorkspaces))
        values = read.filter { order.contains($0.key) }
    }

    var json: JSONValue { .object(values.mapValues(\.json)) }

    /// Keeps what a workspace has as the last one saved; nothing forgets it. The oldest go when there are too many.
    mutating func save(_ value: Value, for workspaceId: String) {
        order.removeAll { $0 == workspaceId }
        if value.isEmpty {
            values[workspaceId] = nil
        } else {
            order.append(workspaceId)
            values[workspaceId] = value
        }
        for oldest in order.dropLast(Self.mostWorkspaces) {
            values[oldest] = nil
        }
        order = Array(order.suffix(Self.mostWorkspaces))
    }

    /// Read again after another window's change: the workspaces keep the order they had, new ones come last.
    mutating func keepOrder(of before: ByWorkspace) {
        let known = before.order.filter { values[$0] != nil }
        order = known + order.filter { !known.contains($0) }
    }
}
