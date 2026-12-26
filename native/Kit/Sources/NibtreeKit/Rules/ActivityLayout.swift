/// An edge of the window with an activity bar.
public enum WindowSide: String, CaseIterable, Sendable {
    case left, right
}

/// One of the four places of the activity bars' icons: each bar's top and bottom group.
public enum ActivitySlot: String, CaseIterable, Sendable {
    case leftTop = "left-top"
    case leftBottom = "left-bottom"
    case rightTop = "right-top"
    case rightBottom = "right-bottom"

    public var side: WindowSide {
        switch self {
        case .leftTop, .leftBottom: .left
        case .rightTop, .rightBottom: .right
        }
    }

    /// As the menu of an icon says it.
    public var name: String {
        switch self {
        case .leftTop: "Left Top"
        case .leftBottom: "Left Bottom"
        case .rightTop: "Right Top"
        case .rightBottom: "Right Bottom"
        }
    }
}

/// An icon of the activity bars. All but two open a side panel.
public enum Activity: String, CaseIterable, Sendable {
    case changes, branches, log, scripts, terminal, files, ai, notifications

    /// Nil for the Log, which opens in the middle, and the terminal at the bottom.
    public var panel: SidePanel? { SidePanel(rawValue: rawValue) }
}

/// Where each icon of the two activity bars is, in order (`ui/web/src/lib/logic/activityLayout.ts`). It always has
/// every icon once.
public struct ActivityLayout: Hashable, Sendable {
    private var slots: [ActivitySlot: [Activity]]

    /// Where every icon starts (`DEFAULT_ACTIVITY_LAYOUT` in `sidePanels.ts`).
    public static let usual = ActivityLayout(slots: [
        .leftTop: [.changes, .branches, .log],
        .leftBottom: [.scripts, .terminal],
        .rightTop: [.files, .ai],
        .rightBottom: [.notifications],
    ])

    private init(slots: [ActivitySlot: [Activity]]) {
        self.slots = slots
    }

    /// The icons of a slot, from the top.
    public subscript(slot: ActivitySlot) -> [Activity] { slots[slot] ?? [] }

    public func slot(of activity: Activity) -> ActivitySlot {
        ActivitySlot.allCases.first { self[$0].contains(activity) } ?? .leftTop
    }

    public func side(of activity: Activity) -> WindowSide {
        slot(of: activity).side
    }

    /// Takes the icon out of its slot and puts it at a place of another or the same one, at the end without an `index`.
    public mutating func move(_ activity: Activity, to slot: ActivitySlot, at index: Int? = nil) {
        let from = self.slot(of: activity)
        guard let place = self[from].firstIndex(of: activity) else {
            return
        }
        var left = self[from]
        left.remove(at: place)
        slots[from] = left
        // Dropped further down its own slot: the gap it left moves the rest up by one.
        let shift = index.map { from == slot && $0 > place ? 1 : 0 } ?? 0
        var target = self[slot]
        target.insert(activity, at: max(0, min(target.count, (index ?? target.count) - shift)))
        slots[slot] = target
    }

    /// What a file holds, made safe: every known icon once, in the slot and order of the file. One the file does not
    /// have, such as a new one, goes to its usual slot; anything that is no layout is the usual one.
    init(reading json: JSONValue?) {
        var seen: Set<Activity> = []
        slots = [:]
        for slot in ActivitySlot.allCases {
            slots[slot] = (json?[slot.rawValue]?.texts ?? [])
                .compactMap { Activity(rawValue: $0) }.filter { seen.insert($0).inserted }
        }
        for slot in ActivitySlot.allCases {
            slots[slot, default: []] += Self.usual[slot].filter { !seen.contains($0) }
        }
    }

    var json: JSONValue {
        .object(
            Dictionary(
                uniqueKeysWithValues: ActivitySlot.allCases.map { slot in
                    (slot.rawValue, .texts(self[slot].map(\.rawValue)))
                }))
    }
}
