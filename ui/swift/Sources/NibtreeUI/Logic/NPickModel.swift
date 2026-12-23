import CoreGraphics

/// One choice of an `NPickList`.
public struct NPickItem: Equatable, Sendable {
    /// What `onPick` gets; no two items of a list have the same.
    public let value: String
    public let label: String
    /// Shown dimmed after the label, e.g. "current" or a commit id.
    public let description: String?
    /// Items with the same group are listed under one heading, in the order given.
    public let group: String?
    /// Always listed, whatever the filter, like a "Create new branch..." entry.
    public let pinned: Bool
    public let disabled: Bool

    public init(
        value: String, label: String, description: String? = nil, group: String? = nil, pinned: Bool = false,
        disabled: Bool = false
    ) {
        self.value = value
        self.label = label
        self.description = description
        self.group = group
        self.pinned = pinned
        self.disabled = disabled
    }
}

/// A row of a pick list: a group's heading or an item.
enum NPickRow: Equatable, Sendable {
    case group(String)
    case item(NPickItem)

    /// The item a key or a click can pick, if this row is one.
    var enabled: NPickItem? {
        if case .item(let item) = self, !item.disabled { item } else { nil }
    }
}

/// The rows of a filterable pick list and the moves over them: the Swift side of ui/web `logic/pickModel.ts`.
enum NPickModel {
    private static func words(_ query: String) -> [Substring] {
        query.lowercased().split(whereSeparator: \.isWhitespace)
    }

    private static func matches(_ item: NPickItem, _ words: [Substring]) -> Bool {
        let text = "\(item.label) \(item.description ?? "")".lowercased()
        return words.allSatisfy { text.contains($0) }
    }

    /// The items that hold every typed word, under their group headings; pinned items are always listed.
    static func rows(_ items: [NPickItem], query: String) -> [NPickRow] {
        let words = words(query)
        var rows: [NPickRow] = []
        var group: String?
        for item in items where item.pinned || words.isEmpty || matches(item, words) {
            if let heading = item.group, heading != group {
                rows.append(.group(heading))
            }
            group = item.group
            rows.append(.item(item))
        }
        return rows
    }

    /// The next enabled item's row after `from` in `direction` (1 or -1), staying put at the ends.
    static func step(_ rows: [NPickRow], from: Int, direction: Int) -> Int {
        var index = from + direction
        while rows.indices.contains(index) {
            if rows[index].enabled != nil {
                return index
            }
            index += direction
        }
        return from
    }

    /// The row highlighted after the filter changes: the first enabled unpinned item while filtering, else the first
    /// enabled one; -1 when there is none.
    static func initial(_ rows: [NPickRow], query: String) -> Int {
        if !words(query).isEmpty, let match = rows.firstIndex(where: { $0.enabled?.pinned == false }) {
            return match
        }
        return rows.firstIndex { $0.enabled != nil } ?? -1
    }
}

/// Where the keys or the pointer moved the highlight, good for the rows it was made on only: other items or another
/// filter start again from `NPickModel.initial`.
struct NPickMove: Equatable, Sendable {
    let index: Int
    let query: String
    let items: [NPickItem]
    /// Where the pointer was when a key moved the highlight; nil when the pointer did.
    let pointer: CGPoint?

    func holds(_ items: [NPickItem], query: String) -> Bool {
        self.query == query && self.items == items
    }
}
