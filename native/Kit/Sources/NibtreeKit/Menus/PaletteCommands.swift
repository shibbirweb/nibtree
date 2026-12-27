/// A command in the Command Palette, with the letters that match (`PaletteItem` in `src/lib/commands/registry.ts`).
public struct PaletteCommand: Hashable, Sendable {
    public let id: CommandId
    public let category: MarkedText
    public let title: MarkedText
    /// "⇧⌘P".
    public let keys: String?
    public let isEnabled: Bool
    public let isChecked: Bool
    public let reason: String?

    init(_ view: CommandView, _ indices: [Int] = []) {
        let category = view.command.category
        id = view.command.id
        self.category = MarkedText(category, indices)
        // After ": ".
        title = MarkedText(view.title, indices, offset: category.unicodeScalars.count + 2)
        keys = view.keys.map { KeyText.symbols($0) }
        isEnabled = view.isEnabled
        isChecked = view.isChecked == true
        reason = view.reason
    }
}

/// What the Command Palette lists for a query (`paletteList`).
struct PaletteCommands: Equatable, Sendable {
    /// The commands used last, the last one first. Only without a query.
    var recent: [PaletteCommand] = []
    var others: [PaletteCommand] = []

    /// The last command used is worth so much more, so that it wins when it is close.
    private static let recentBonus = 8.0

    /// Without a query the ones used recently, then the others by their names. With one every match, the best first.
    /// The ones that cannot run now come last either way.
    init(_ views: [CommandView], query: String, recent recentIds: [String]) {
        let listed = views.filter(\.command.isInPalette)
        let ranks = Dictionary(
            recentIds.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let rank = { (view: CommandView) in ranks[view.command.id.rawValue] }
        guard !SettingValues.trimmed(query).isEmpty else {
            recent = listed.filter { rank($0) != nil }.sorted { (rank($0) ?? 0) < (rank($1) ?? 0) }
                .map { PaletteCommand($0) }
            others = listed.filter { rank($0) == nil }.map { Found(view: $0, score: 0) }.sorted()
                .map { PaletteCommand($0.view) }
            return
        }
        let found = listed.compactMap { view -> Found? in
            guard let match = FuzzyMatch(query, in: view.label) else {
                return nil
            }
            let bonus = rank(view).map {
                Self.recentBonus * (1 - Double($0) / Double(max(1, recentIds.count)))
            }
            return Found(view: view, score: match.score + (bonus ?? 0), indices: match.indices)
        }
        others = found.sorted().map { PaletteCommand($0.view, $0.indices) }
    }

    private struct Found: Comparable {
        let view: CommandView
        let score: Double
        let indices: [Int]
        let label: LabelOrder

        init(view: CommandView, score: Double, indices: [Int] = []) {
            self.view = view
            self.score = score
            self.indices = indices
            label = LabelOrder(view.label)
        }

        static func < (first: Found, second: Found) -> Bool {
            if first.view.isEnabled != second.view.isEnabled {
                return first.view.isEnabled
            }
            return first.score == second.score ? first.label < second.label : first.score > second.score
        }

        static func == (first: Found, second: Found) -> Bool {
            !(first < second) && !(second < first)
        }
    }
}

extension CommandView {
    /// "Git: Push (2 ahead)".
    var label: String { "\(command.category): \(title)" }

    /// For a command that this app does not have yet.
    func unavailable(_ reason: String) -> CommandView {
        CommandView(
            command: command, title: title, keys: keys, isEnabled: false, isChecked: isChecked, reason: reason)
    }

    /// What the Command Palette of a window lists. Of the items that are not there yet it says so.
    public static func inPalette(
        _ inputs: MenuInputs, custom: CustomKeys, has: (CommandId) -> Bool
    ) -> [CommandView] {
        all(inputs: inputs, custom: custom).filter { !CommandId.leftOut.contains($0.command.id) }.map { view in
            has(view.command.id) || !view.isEnabled ? view : view.unavailable("Not in Nibtree Native yet")
        }
    }
}

/// The order of labels in English as `localeCompare` has it, the same on every system: signs, then digits, then letters
/// whatever their case. Between two that only differ in that a small letter comes first.
struct LabelOrder: Comparable {
    private let places: [UInt32]
    private let cases: [Bool]

    private static let signs: [Unicode.Scalar: UInt32] = {
        let order = " _-,;:!?.'\"()[]{}@*/\\&#%`^+<=>|~$0123456789"
        return Dictionary(uniqueKeysWithValues: order.unicodeScalars.enumerated().map { ($1, UInt32($0)) })
    }()

    init(_ label: String) {
        let scalars = Array(label.unicodeScalars)
        places = scalars.map { scalar in
            Self.signs[scalar] ?? 100 + (scalar.properties.lowercaseMapping.unicodeScalars.first ?? scalar).value
        }
        cases = scalars.map(\.properties.isUppercase)
    }

    static func < (first: LabelOrder, second: LabelOrder) -> Bool {
        if first.places != second.places {
            return first.places.lexicographicallyPrecedes(second.places)
        }
        return first.cases.lexicographicallyPrecedes(second.cases) { !$0 && $1 }
    }
}
