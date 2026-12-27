@testable import NibtreeKit

/// What the test's core says of the index of symbols, and what it was asked.
struct SymbolPlay {
    var progress = SymbolSearchProgress(files: 6, symbols: 3, done: true, truncated: false)
    var items = [
        Samples.symbol("Cart", .class, line: 1), Samples.symbol("add", .method, in: "Cart", line: 4),
        Samples.symbol("addAll", .function, line: 9),
    ]
    /// "scope query" of each question.
    var asked: [String] = []
    var opened = 0
    var channelId: UInt32?
    var outline = OutlineResult()
    /// The texts that an outline was asked for.
    var outlined: [String] = []
}

extension Samples {
    static func symbol(
        _ name: String, _ kind: SymbolKind, in container: String? = nil, line: Int, root: String = "/w",
        indices: [Int] = [0]
    ) -> SymbolSearchItem {
        SymbolSearchItem(
            name: name, kind: kind, container: container, path: "\(root)/src/cart.ts", root: root,
            relativePath: "src/cart.ts", line: line, column: 3, indices: indices, containerIndices: [], score: 1)
    }
}

extension StorePlayer {
    func answerSymbols(_ call: CoreCall) {
        switch call.command {
        case "symbol_search_open":
            search.symbols.opened += 1
            search.symbols.channelId = argument("progress", of: call).split(separator: ":").last.flatMap { UInt32($0) }
            answer(call, search.symbols.progress)
        case "document_symbols":
            search.symbols.outlined.append(argument("text", of: call))
            answer(call, search.symbols.outline)
        default:
            let (query, scope) = (argument("query", of: call), argument("scope", of: call))
            search.symbols.asked.append("\(scope) \(query)")
            let items = search.symbols.items.filter { item in
                let isClass = item.kind == .class
                return item.name.contains(query) && (scope == "all" || isClass == (scope == "classes"))
            }
            let progress = search.symbols.progress
            answer(
                call,
                SymbolSearchResults(
                    items: items, matched: items.count, files: progress.files, symbols: progress.symbols,
                    done: progress.done, truncated: progress.truncated))
        }
    }

    /// The index of symbols tells how far it is.
    func tell(_ progress: SymbolSearchProgress) throws {
        search.symbols.progress = progress
        if let channelId = search.symbols.channelId {
            core.send(.json(try CoreJSON.encode(progress)), channelId: channelId)
        }
    }
}
