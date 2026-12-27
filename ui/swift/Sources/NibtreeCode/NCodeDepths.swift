/// Bracket pair colors: each pair has a color by how deep it is in others (`src/lib/editor/bracketDepth.ts`). The web
/// asks its syntax tree which brackets are code; here the inks say it, so there is no second reader of the text.
package enum NCodeDepth {
    /// How many colors there are; deeper down they repeat.
    package static let colors = 3

    /// A bracket with its color, counted from 0; nil when nothing opened it.
    package struct Bracket: Hashable, Sendable {
        package let place: Int
        package let color: Int?

        package init(place: Int, color: Int?) {
            self.place = place
            self.color = color
        }
    }

    /// What is open at a place.
    package struct State: Equatable, Sendable {
        package var depth = 0
        /// The depths at which a `${` of a text began: neither it nor its end has a color, but what is in it.
        fileprivate var holes: [Int] = []
        /// Where in a page a place is.
        fileprivate var spot = Spot.text

        package init(depth: Int = 0) { self.depth = depth }
    }

    fileprivate enum Spot: Equatable, Sendable {
        /// Between tags, where nothing is code.
        case text
        case tag(isCode: Bool)
        /// In a value of a tag: code in it, as in `onclick`, has other inks than a plain one.
        case value(quote: UInt16, isCode: Bool)
        /// In `<script>` or `<style>`.
        case code
    }

    /// Goes over some units, from the start of a line, with what is open before them. Returns what is open after them.
    package static func walk(
        _ units: [UInt16], tones: [NCodeInk.Tone?], from start: Int, _ state: State, in language: NCodeLanguage,
        _ visit: ((Bracket) -> Void)? = nil
    ) -> State {
        // Markdown has links and lists of brackets, and no code that the web reads.
        guard language != .md else {
            return state
        }
        let isPage = language == .html || language == .svelte
        let hasHoles = isPage || language == .ts || language == .tsx || language == .js
        var state = state
        for (index, unit) in units.enumerated() {
            if isPage, unit == 60 || unit == 62 || unit == 34 || unit == 39 {
                state.pass(unit, before: units[(index + 1)...])
                continue
            }
            // All six are signs of ASCII, and few units are any of them.
            guard unit == 40 || unit == 41 || unit == 91 || unit == 93 || unit == 123 || unit == 125 else {
                continue
            }
            let tone = tones[index]
            guard tone != .string, tone != .comment, !isPage || state.isCode else {
                continue
            }
            if hasHoles, unit == 123, index > 0, units[index - 1] == 36 {
                state.holes.append(state.depth)
            } else if unit == 125, state.holes.last == state.depth {
                state.holes.removeLast()
            } else if unit == 40 || unit == 91 || unit == 123 {
                visit?(Bracket(place: start + index, color: state.depth % colors))
                state.depth += 1
            } else if state.depth == 0 {
                visit?(Bracket(place: start + index, color: nil))
            } else {
                state.depth -= 1
                visit?(Bracket(place: start + index, color: state.depth % colors))
            }
        }
        return state
    }
}

extension NCodeDepth.State {
    fileprivate var isCode: Bool {
        switch spot {
        case .code, .value: true
        case .text, .tag: false
        }
    }

    /// A sign of markup: `<`, `>` or a quote.
    fileprivate mutating func pass(_ unit: UInt16, before rest: ArraySlice<UInt16>) {
        let isOpen = unit == 60
        switch spot {
        case .text where isOpen:
            if let first = rest.first, first.isLetter || first == 47 {
                spot = .tag(isCode: Self.starts(rest, with: "script") || Self.starts(rest, with: "style"))
            }
        case .code where isOpen:
            if Self.starts(rest, with: "/script") || Self.starts(rest, with: "/style") {
                // Each piece of code begins anew.
                self = NCodeDepth.State()
                spot = .tag(isCode: false)
            }
        case .tag(let isCode):
            if unit == 62 {
                self = NCodeDepth.State()
                spot = isCode ? .code : .text
            } else if !isOpen {
                spot = .value(quote: unit, isCode: isCode)
            }
        case .value(let quote, let isCode) where unit == quote:
            self = NCodeDepth.State()
            spot = .tag(isCode: isCode)
        case .text, .code, .value: break
        }
    }

    private static func starts(_ units: ArraySlice<UInt16>, with name: String) -> Bool {
        let name = Array(name.utf16)
        guard units.count >= name.count else {
            return false
        }
        // Tags have no case; a slash is the same with this bit.
        return zip(units, name).allSatisfy { $0 | 0x20 == $1 }
            && !(units.dropFirst(name.count).first ?? 32).isLetter
    }
}

/// Which brackets are open at the start of every so many lines, so that nothing above the screen is read again.
package struct NCodeDepths: Sendable {
    package static let step = 64
    /// Of line 0, `step`, two steps and so on, as far as anybody asked.
    private var known = [NCodeDepth.State()]

    package init() {}

    /// For the tests: how many are known.
    package var count: Int { known.count }

    /// The text or its inks changed from this line on.
    package mutating func forget(from line: Int) {
        let kept = max(0, line) / Self.step + 1
        if kept < known.count {
            known.removeLast(known.count - kept)
        }
    }

    /// The brackets of some lines with their colors, in the order of the text.
    package mutating func brackets(
        in lines: Range<Int>, of source: NCodeSource, _ language: NCodeLanguage
    ) -> [NCodeDepth.Bracket] {
        let lines = lines.clamped(to: 0..<source.starts.count)
        guard !lines.isEmpty else {
            return []
        }
        while known.count <= lines.lowerBound / Self.step {
            let first = (known.count - 1) * Self.step
            known.append(Self.walk(first..<first + Self.step, of: source, known[known.count - 1], language))
        }
        let block = lines.lowerBound / Self.step
        let state = Self.walk(block * Self.step..<lines.lowerBound, of: source, known[block], language)
        var found: [NCodeDepth.Bracket] = []
        _ = Self.walk(lines, of: source, state, language) { found.append($0) }
        return found
    }

    private static func walk(
        _ lines: Range<Int>, of source: NCodeSource, _ state: NCodeDepth.State, _ language: NCodeLanguage,
        _ visit: ((NCodeDepth.Bracket) -> Void)? = nil
    ) -> NCodeDepth.State {
        guard !lines.isEmpty else {
            return state
        }
        let end = lines.upperBound < source.starts.count ? source.starts[lines.upperBound] : source.length
        let range = source.starts[lines.lowerBound]..<end
        return NCodeDepth.walk(
            source.slice(range), tones: source.tones(in: range), from: range.lowerBound, state, in: language,
            visit)
    }
}
