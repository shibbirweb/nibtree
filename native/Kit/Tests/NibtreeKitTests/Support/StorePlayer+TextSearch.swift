@testable import NibtreeKit

/// A text search that the test's core was asked for and has not ended.
struct PlayedSearch {
    let call: CoreCall
    let searchId: Int
    let query: String
    let options: TextSearchOptions
    let channelId: UInt32
}

/// What the test's core was asked about the texts in the files. It sends no line by itself.
struct TextPlay {
    var searches: [PlayedSearch] = []
    var cancelled: [Int] = []
    /// The requests of each replace, as they were sent, and their numbers.
    var replaces: [JSONValue] = []
    var replaceIds: [Int] = []
    var replaceCancels: [Int] = []
    /// What a count finds and what a write did.
    var counted = ReplaceOutcome()
    var written = ReplaceOutcome()
    var replaceFailure: String?
}

extension Samples {
    static func found(_ path: String, _ lines: Int...) -> TextFileMatches {
        TextFileMatches(
            path: "/w/\(path)", root: "/w", relativePath: path,
            lines: lines.map { TextLineMatch(line: $0, column: 5, text: "let cart = 1", ranges: [[4, 8]]) })
    }

    static func batch(_ files: [TextFileMatches], done: Bool = false, error: String? = nil) -> TextSearchBatch {
        TextSearchBatch(
            files: files, done: done, matches: files.map(\.lines.count).reduce(0, +), filesMatched: files.count,
            filesSearched: files.count, more: false, error: error)
    }

    static func outcome(_ files: (path: String, count: Int)..., preview: Bool = false) -> ReplaceOutcome {
        var outcome = ReplaceOutcome()
        outcome.files = files.map { file in
            ReplacedFile(path: "/w/\(file.path)", root: "/w", relativePath: file.path, replacements: file.count)
        }
        outcome.replacements = files.map(\.count).reduce(0, +)
        outcome.preview = preview
        return outcome
    }
}

extension StorePlayer {
    private func number(_ name: String, _ arguments: JSONValue?) -> Int {
        if case .number(let number)? = arguments?[name] { Int(number) } else { 0 }
    }

    func answerTextSearch(_ call: CoreCall) {
        let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
        switch call.command {
        case "text_search":
            let isOn = { (name: String) in arguments?["options"]?[name] == .bool(true) }
            search.texts.searches.append(
                PlayedSearch(
                    call: call, searchId: number("searchId", arguments), query: argument("query", of: call),
                    options: TextSearchOptions(
                        matchCase: isOn("matchCase"), wholeWords: isOn("wholeWords"), regex: isOn("regex")),
                    channelId: argument("results", of: call).split(separator: ":").last.flatMap { UInt32($0) } ?? 0))
        case "text_search_cancel":
            search.texts.cancelled.append(number("searchId", arguments))
            core.answer(call, "null")
        case "replace_in_files_cancel":
            search.texts.replaceCancels.append(number("replaceId", arguments))
            core.answer(call, "null")
        default:
            answerReplace(call, arguments)
        }
    }

    private func answerReplace(_ call: CoreCall, _ arguments: JSONValue?) {
        let request = arguments?["request"] ?? .null
        search.texts.replaces.append(request)
        search.texts.replaceIds.append(number("replaceId", arguments))
        if let failure = search.texts.replaceFailure {
            core.fail(call, #"{"kind":"io","message":"\#(failure)"}"#)
        } else {
            answer(call, request["preview"] == .bool(true) ? search.texts.counted : search.texts.written)
        }
    }

    /// Sends what a search found; the last batch ends it.
    func send(_ batch: TextSearchBatch, to played: PlayedSearch) throws {
        core.send(.json(try CoreJSON.encode(batch)), channelId: played.channelId)
        if batch.done {
            core.answer(played.call, "null")
        }
    }
}
