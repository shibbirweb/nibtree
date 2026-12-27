/// The badge of a symbol's kind (`KIND_INFO` in `src/lib/search/symbolSearchModel.ts`).
public struct SymbolBadgeLook: Hashable, Sendable {
    /// Its color, as `NSymbolBadge` calls it.
    public enum Tone: String, Sendable {
        case type, interface, function, constant
    }

    public let letter: String
    public let label: String
    public let tone: Tone

    private init(_ letter: String, _ label: String, _ tone: Tone) {
        (self.letter, self.label, self.tone) = (letter, label, tone)
    }

    public init(_ kind: SymbolKind) {
        switch kind {
        case .class: self.init("C", "Class", .type)
        case .interface: self.init("I", "Interface", .interface)
        case .trait: self.init("T", "Trait", .interface)
        case .struct: self.init("S", "Struct", .type)
        case .enum: self.init("E", "Enum", .type)
        case .type: self.init("T", "Type", .type)
        case .protocol: self.init("P", "Protocol", .interface)
        case .record: self.init("R", "Record", .type)
        case .object: self.init("O", "Object", .type)
        case .module: self.init("N", "Module", .interface)
        case .function, .unknown: self.init("F", "Function", .function)
        case .method: self.init("M", "Method", .function)
        case .constant: self.init("K", "Constant", .constant)
        case .heading: self.init("H", "Heading", .interface)
        }
    }
}

/// A class, function or the like in a popup that searches (`symbolRows`).
public struct SymbolRow: Hashable, Sendable {
    /// One for each definition.
    public let id: String
    /// Absolute.
    public let path: String
    public let place: TextPlace
    public let badge: SymbolBadgeLook
    public let name: MarkedText
    /// The class it is in.
    public let container: MarkedText?
    /// "in Cart".
    public var inContainer: MarkedText? { container?.behind("in ") }
    /// "cart.ts:42".
    public let location: String
    /// The path below the workspace folder with the line, led by that folder's name when there are several.
    public let title: String

    init(_ item: SymbolSearchItem, folderName: String?) {
        id = "\(item.path):\(item.line):\(item.column):\(item.name)"
        path = item.path
        place = TextPlace(line: item.line, column: item.column)
        badge = SymbolBadgeLook(item.kind)
        name = MarkedText(item.name, item.indices)
        container = item.container.flatMap { $0.isEmpty ? nil : MarkedText($0, item.containerIndices) }
        location = "\(FilePath.split(item.relativePath).name):\(item.line)"
        title = (folderName.map { "\($0)/" } ?? "") + "\(item.relativePath):\(item.line)"
    }

    static func rows(_ items: [SymbolSearchItem], in folders: [WorkspaceFolder]) -> [SymbolRow] {
        items.map { SymbolRow($0, folderName: WorkspaceFolder.shownName(of: $0.root, in: folders)) }
    }
}

extension WorkspaceFolder {
    /// The name of a folder where it leads a path: only when there are several.
    static func shownName(of root: String, in folders: [WorkspaceFolder]) -> String? {
        folders.count > 1 ? folders.first { WorkspacePaths.isSame($0.root, root) }?.name : nil
    }
}

/// A symbol of the text in the editor (`outlineRows` in `src/lib/quickOpen/quickOpenModel.ts`).
public struct OutlineRow: Hashable, Sendable {
    static let most = 2000
    private static let deepest = 6

    public let id: String
    public let place: TextPlace
    public let badge: SymbolBadgeLook
    public let name: MarkedText
    public let container: String?
    /// Steps to the right, only in the order of the file.
    public let depth: Int

    private init(_ item: OutlineItem, indices: [Int], depth: Int) {
        id = "\(item.line):\(item.column):\(item.name)"
        place = TextPlace(line: item.line, column: item.column)
        badge = SymbolBadgeLook(item.kind)
        name = MarkedText(item.name, indices)
        container = item.container
        self.depth = depth
    }

    /// All in the order of the file, or the ones that match, the best first.
    static func rows(_ items: [OutlineItem], _ query: String, most: Int = OutlineRow.most) -> [OutlineRow] {
        guard !SettingValues.trimmed(query).isEmpty else {
            return items.prefix(most).map { OutlineRow($0, indices: [], depth: min($0.depth, deepest)) }
        }
        let found = items.enumerated().compactMap { index, item in
            FuzzyMatch(query, in: item.name).map { (item: item, match: $0, index: index) }
        }
        let sorted = found.sorted { first, second in
            (second.match.score, first.item.line, first.index) < (first.match.score, second.item.line, second.index)
        }
        return sorted.prefix(most).map { OutlineRow($0.item, indices: $0.match.indices, depth: 0) }
    }
}
