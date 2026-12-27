/// Colors a Dockerfile the way CodeMirror's legacy mode does on the web (`mode/dockerfile.js`, with the rules of
/// `simple-mode.js`): each part tries its rules in order, and the first that fits says what comes next.
struct NCodeDocker: NCodeStreamMode {
    private enum Part {
        case start, from, array, expose, arguments
        /// A string that goes on, in the arguments.
        case string(quote: NCodeLetter)
    }

    private var part = Part.start
    /// The pieces of a line that a rule has read already.
    private var pending: [(end: Int, style: NCodeStreamStyle)] = []

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        paint(sheet, range, NCodeDocker())
    }

    mutating func token(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if !pending.isEmpty {
            let piece = pending.removeFirst()
            stream.spot = piece.end
            return piece.style
        }
        switch part {
        case .start: return start(&stream)
        case .from: return from(&stream)
        case .array: return array(&stream)
        case .expose: return expose(&stream)
        case .arguments: return arguments(&stream)
        case .string(let quote): return string(&stream, quote)
        }
    }

    private mutating func start(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        guard stream.isAtStart else {
            stream.skipToEnd()
            return .plain
        }
        if isComment(stream) {
            stream.skipToEnd()
            return .comment
        }
        let word = stream.indentEnd
        let wordEnd = stream.skip(from: word, while: \.isLetter)
        let name = stream.sheet.string(word..<wordEnd).lowercased()
        let next = stream.skip(from: wordEnd, while: \.isSpace)
        if name == "from", stream.letter(wordEnd)?.isWord != true {
            part = .from
        } else if !Self.instructions.contains(name) {
            stream.skipToEnd()
            return .plain
        } else if next == stream.end || stream.letter(next) == "#" {
            // An instruction without arguments: what comes after it is a mistake.
            pending = next == stream.end ? [] : [(next, .plain), (stream.end, .mistake)]
        } else if next == wordEnd {
            stream.skipToEnd()
            return .plain
        } else if Self.shells.contains(name), stream.letter(next) == "[" {
            part = .array
            pending = [(next + 1, .plain)]
        } else {
            part = name == "expose" ? .expose : .arguments
            pending = [(next, .plain)]
        }
        if word == stream.begin {
            stream.spot = wordEnd
            return .keyword
        }
        pending.insert((wordEnd, .keyword), at: 0)
        stream.spot = word
        return .plain
    }

    /// After `FROM`: an image, and `AS` before its name.
    private mutating func from(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        part = .start
        let image = stream.skip(from: stream.spot, while: \.isSpace)
        if image == stream.end {
            stream.skipToEnd()
            return .plain
        }
        if stream.letter(image) == "#" {
            pending = [(stream.end, .mistake)]
            stream.spot = image
            return .plain
        }
        let imageEnd = stream.skip(from: image) { !$0.isSpace }
        let word = stream.skip(from: imageEnd, while: \.isSpace)
        if stream.letter(word)?.isEither("a") == true, stream.letter(word + 1)?.isEither("s") == true {
            pending = [(word + 2, .keyword)]
            stream.spot = word
        }
        return .plain
    }

    private mutating func array(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if stream.eat("]") {
            part = .start
            return .plain
        }
        if stream.eat("\"") {
            stream.spot = textEnd(stream, from: stream.spot, "\"")
            _ = stream.eat("\"")
            return .string
        }
        stream.spot += 1
        return .plain
    }

    private mutating func expose(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        let isNumber = stream.eatWhile(\.isDigit)
        if !isNumber {
            stream.eatWhile { !$0.isDigit }
        }
        if stream.isAtEnd {
            part = .start
        }
        return isNumber ? .number : .plain
    }

    private mutating func arguments(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if stream.isAtStart, isComment(stream) {
            stream.skipToEnd()
            return .comment
        }
        let letter = stream.peek
        if let quote = letter, quote == "\"" || quote == "'" {
            let stop = textEnd(stream, from: stream.spot + 1, quote)
            let close = stream.letter(stop) == quote ? stop + 1 : stop
            if close == stream.end {
                stream.skipToEnd()
                part = .start
            } else {
                stream.spot += 1
                part = .string(quote: quote)
            }
            return .string
        }
        let start = stream.spot
        stream.eatWhile { $0 != "#" && $0 != "\"" && $0 != "'" }
        if stream.spot == start {
            part = .start
        } else if stream.isAtEnd {
            let last = stream.letter(stream.end - 1)
            // A line that goes on. One letter alone does not count.
            if stream.spot == start + 1 || (last != "\\" && last != "`") {
                part = .start
            }
        }
        return .plain
    }

    private mutating func string(_ stream: inout NCodeStream, _ quote: NCodeLetter) -> NCodeStreamStyle {
        let stop = textEnd(stream, from: stream.spot, quote)
        if stop > stream.spot {
            stream.spot = stop
            return .string
        }
        if stream.eat(quote) {
            part = .arguments
            return .string
        }
        // A backslash that ends the line.
        stream.spot += 1
        return .plain
    }

    private func isComment(_ stream: NCodeStream) -> Bool {
        stream.letter(stream.indentEnd) == "#"
    }

    /// Where the text from `start` ends: at its quote, at a backslash with nothing after it, or with the line.
    private func textEnd(_ stream: NCodeStream, from start: Int, _ quote: NCodeLetter) -> Int {
        var place = start
        while let letter = stream.letter(place), letter != quote {
            if letter == "\\" {
                guard place + 1 < stream.end else {
                    return place
                }
                place += 1
            }
            place += 1
        }
        return place
    }

    private static let shells: Set<String> = ["run", "cmd", "entrypoint", "shell"]
    private static let instructions: Set<String> = [
        "from", "expose", "run", "cmd", "entrypoint", "shell", "arg", "maintainer", "label", "env", "add", "copy",
        "volume", "user", "workdir", "onbuild", "stopsignal", "healthcheck",
    ]
}
