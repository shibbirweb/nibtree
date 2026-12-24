/// Something around blocks of a rich document: a quote, a list, one of its items, a table and its parts. Blocks next to
/// each other with the same container are in it together, so there is no tree to keep in order.
struct NRichContainer: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case quote
        /// `start` is its first number. A loose one has blank lines between its items in the source.
        case list(isNumbered: Bool, start: Int, isLoose: Bool)
        /// A task has a box; nil is a plain item.
        case item(isDone: Bool?)
        case table([NRichAlign])
        case row
        case cell(isTitle: Bool)
    }

    var id: Int
    var kind: Kind

    var isList: Bool {
        if case .list = kind { true } else { false }
    }

    var isItem: Bool {
        if case .item = kind { true } else { false }
    }

    var isTable: Bool {
        if case .table = kind { true } else { false }
    }

    var isCell: Bool {
        if case .cell = kind { true } else { false }
    }

    /// Whether its children are only of one kind, which no other block may stand between.
    var isFrame: Bool { isList || isTable || kind == .row }
}

/// A table column's alignment, as in the line under its titles.
enum NRichAlign: String, Sendable {
    case natural = ""
    case left, center, right
}

/// One block of words, or a rule or a piece of HTML, which are chosen whole.
struct NRichBlock: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case paragraph
        case heading(Int)
        /// Code with the words after its fence, such as its language.
        case code(String)
        case rule
        case html(String)
    }

    var id: Int
    /// What it is in, from the outside in.
    var path: [NRichContainer] = []
    var kind = Kind.paragraph
    var text = NRichText()

    /// It has no words to put a caret in.
    var isAtom: Bool {
        switch kind {
        case .rule, .html: true
        case .paragraph, .heading, .code: false
        }
    }

    var isCode: Bool {
        if case .code = kind { true } else { false }
    }

    var isEmptyParagraph: Bool { kind == .paragraph && text.isEmpty }
    var itemDepth: Int? { path.lastIndex { $0.isItem } }
    var cellDepth: Int? { path.lastIndex { $0.isCell } }
    var table: NRichContainer? { path.last { $0.isTable } }

    /// The task box it is under, by its item.
    var task: (item: Int, isDone: Bool)? {
        guard let depth = itemDepth, case .item(let isDone?) = path[depth].kind else {
            return nil
        }
        return (path[depth].id, isDone)
    }
}

/// A rich document: its blocks in reading order. There always is one.
struct NRichDocument: Equatable, Sendable {
    var blocks: [NRichBlock]
    private var lastId: Int

    init(_ blocks: [NRichBlock] = [], lastId: Int = 0) {
        self.blocks = blocks
        self.lastId = lastId
        if blocks.isEmpty {
            self.blocks = [NRichBlock(id: newId())]
        }
    }

    mutating func newId() -> Int {
        lastId += 1
        return lastId
    }

    mutating func container(_ kind: NRichContainer.Kind) -> NRichContainer {
        NRichContainer(id: newId(), kind: kind)
    }

    // MARK: Groups

    /// The blocks in the same container at `depth` as the block at `index`; only itself when it is not that deep.
    func group(_ index: Int, depth: Int) -> Range<Int> {
        Self.group(blocks[...], index, depth: depth)
    }

    static func group(_ blocks: ArraySlice<NRichBlock>, _ index: Int, depth: Int) -> Range<Int> {
        guard blocks[index].path.count > depth else {
            return index..<(index + 1)
        }
        let id = blocks[index].path[depth].id
        func isInside(_ other: Int) -> Bool {
            blocks[other].path.count > depth && blocks[other].path[depth].id == id
        }
        var (low, high) = (index, index + 1)
        while low > blocks.startIndex, isInside(low - 1) {
            low -= 1
        }
        while high < blocks.endIndex, isInside(high) {
            high += 1
        }
        return low..<high
    }

    /// What is in `blocks` at `depth`, one after the other.
    static func groups(_ blocks: ArraySlice<NRichBlock>, depth: Int) -> [Range<Int>] {
        var groups: [Range<Int>] = []
        var index = blocks.startIndex
        while index < blocks.endIndex {
            let group = group(blocks[index...], index, depth: depth)
            groups.append(group)
            index = group.upperBound
        }
        return groups
    }

    /// The blocks the source has at its top level, in the form two of them can be compared in.
    var tops: [[NRichBlock]] {
        Self.groups(blocks[...], depth: 0).map { Self.plain(blocks[$0]) }
            .filter { !$0[0].isEmptyParagraph || !$0[0].path.isEmpty }
    }

    /// Blocks as Markdown keeps them: ids by order, no spaces at the ends, no empty paragraphs but the only one of an
    /// item or a cell.
    static func plain(_ blocks: ArraySlice<NRichBlock>) -> [NRichBlock] {
        var ids: [Int: Int] = [:]
        var out: [NRichBlock] = []
        for index in blocks.indices {
            var block = blocks[index]
            if block.isEmptyParagraph, let last = block.path.indices.last {
                let around = group(blocks, index, depth: last)
                if index != around.lowerBound || !blocks[around].allSatisfy(\.isEmptyParagraph) {
                    continue
                }
            }
            block.id = 0
            for depth in block.path.indices {
                let id = block.path[depth].id
                let known = ids[id] ?? ids.count
                ids[id] = known
                block.path[depth].id = known
            }
            if !block.isCode {
                block.text = block.text.tidied()
            }
            out.append(block)
        }
        return out
    }

    /// Whether two plain forms are the same document. Blank lines between items do not count.
    static func isSame(_ one: [NRichBlock], _ other: [NRichBlock]) -> Bool {
        if one == other {
            return true
        }
        return one.count == other.count && one.map(tight) == other.map(tight)
    }

    private static func tight(_ block: NRichBlock) -> NRichBlock {
        var block = block
        for depth in block.path.indices {
            if case .list(let isNumbered, let start, true) = block.path[depth].kind {
                block.path[depth].kind = .list(isNumbered: isNumbered, start: start, isLoose: false)
            }
        }
        return block
    }
}
