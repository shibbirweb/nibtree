import Foundation

/// A link's address as markdown-it reads, checks and rewrites it, and the characters `&name;` stands for.
enum NMarkdownLinks {
    typealias Units = [UInt16]

    struct Found {
        let end: Int
        let text: String
    }

    static func string(_ units: Units, _ range: Range<Int>) -> String {
        String(decoding: units[range.clamped(to: 0..<units.count)], as: UTF16.self)
    }

    // MARK: Reading

    /// The address at `start`, in `<...>` or up to a space, or nil.
    static func destination(_ units: Units, from start: Int, to end: Int) -> Found? {
        typealias Unit = NMarkdownUnit
        var spot = start
        guard start < end else {
            return nil
        }
        if units[start] == Unit.less {
            spot += 1
            while spot < end {
                let unit = units[spot]
                if unit == .newline || unit == Unit.less {
                    return nil
                }
                if unit == Unit.greater {
                    return Found(end: spot + 1, text: unescape(string(units, (start + 1)..<spot)))
                }
                spot += unit == Unit.backslash && spot + 1 < end ? 2 : 1
            }
            return nil
        }
        var depth = 0
        while spot < end {
            let unit = units[spot]
            if unit <= Unit.space || unit == 127 {
                break
            }
            if unit == Unit.backslash, spot + 1 < end {
                spot += units[spot + 1] == Unit.space ? 1 : 2
                continue
            }
            if unit == Unit.open {
                depth += 1
                if depth > 32 {
                    return nil
                }
            } else if unit == Unit.close {
                if depth == 0 {
                    break
                }
                depth -= 1
            }
            spot += 1
        }
        spot = min(spot, end)
        return spot == start || depth != 0 ? nil : Found(end: spot, text: unescape(string(units, start..<spot)))
    }

    /// The quoted title at `start`, or nil.
    static func title(_ units: Units, from start: Int, to end: Int) -> Found? {
        typealias Unit = NMarkdownUnit
        guard start < end, [Unit.quote, Unit.tick, Unit.open].contains(units[start]) else {
            return nil
        }
        let marker = units[start] == Unit.open ? Unit.close : units[start]
        var spot = start + 1
        while spot < end {
            let unit = units[spot]
            if unit == marker {
                return Found(end: spot + 1, text: unescape(string(units, (start + 1)..<spot)))
            }
            if unit == Unit.open, marker == Unit.close {
                return nil
            }
            spot += unit == Unit.backslash ? 2 : 1
        }
        return nil
    }

    /// `text` without its backslashes, and with its `&name;`s as their characters.
    static func unescape(_ text: String) -> String {
        guard text.utf16.contains(where: { $0 == NMarkdownUnit.backslash || $0 == NMarkdownUnit.amp }) else {
            return text
        }
        let units = Units(text.utf16)
        var out = Units()
        var spot = 0
        while spot < units.count {
            let unit = units[spot]
            if unit == NMarkdownUnit.backslash, spot + 1 < units.count,
                NMarkdownUnit.punctuation.contains(units[spot + 1]) {
                out.append(units[spot + 1])
                spot += 2
            } else if unit == NMarkdownUnit.amp, let found = NMarkdownEntity.at(spot, in: units) {
                out.append(contentsOf: found.text.utf16)
                spot = found.end
            } else {
                out.append(unit)
                spot += 1
            }
        }
        return String(decoding: out, as: UTF16.self)
    }

    /// A reference's name, the same for every spelling of it.
    static func label(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased().uppercased()
    }

    // MARK: Addresses

    private static let kept = Set(
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789;/?:@&=+$,-_.!~*'()#".utf8)

    /// The address with everything unusual in it percent-encoded.
    static func normalize(_ address: String) -> String {
        let bytes = Array(address.utf8)
        var out: [UInt8] = []
        for (index, byte) in bytes.enumerated() {
            let escaped = byte == UInt8(ascii: "%") && index + 2 < bytes.count && isHex(bytes[index + 1])
                && isHex(bytes[index + 2])
            if escaped || kept.contains(byte) {
                out.append(byte)
            } else {
                out.append(contentsOf: String(format: "%%%02X", byte).utf8)
            }
        }
        return String(decoding: out, as: UTF8.self)
    }

    private static func isHex(_ byte: UInt8) -> Bool {
        Character(Unicode.Scalar(byte)).isHexDigit
    }

    /// The address as it is shown: its percent codes as letters, but for the ones that have a meaning.
    static func shown(_ address: String) -> String {
        var allowed = address
        for code in ["%25", "%3B", "%2F", "%3F", "%3A", "%40", "%26", "%3D", "%2B", "%24", "%2C", "%23"] {
            allowed = allowed.replacingOccurrences(of: code, with: "%25" + code.dropFirst(), options: .caseInsensitive)
        }
        return allowed.removingPercentEncoding ?? address
    }

    private static let bad = NPattern("^\\s*(vbscript|javascript|file|data):")
    private static let picture = NPattern("^\\s*data:image/(gif|png|jpeg|webp);")

    /// Whether Markdown may link to it: no scripts, files or data, but for images.
    static func isAllowed(_ address: String) -> Bool {
        !bad.matches(address) || picture.matches(address)
    }

    // MARK: Bare addresses

    private static let word = "[\\p{L}\\p{N}](?:[\\p{L}\\p{N}-]{0,61}[\\p{L}\\p{N}])?"
    /// An address's path: brackets in pairs, and no mark that only ends the sentence around it.
    private static let path =
        "(?:[/?#](?:\\([^\\s()<>]*\\)|\\[[^\\s\\[\\]<>]*\\]|\\{[^\\s\\{\\}<>]*\\}|\"[^\\s\"<>]+\"|'[^\\s'<>]+'"
        + "|'(?=[\\p{L}\\p{N}-])|\\.{2,20}[a-z0-9%/&]|\\.(?![\\s.]|$)|[,;:](?![\\s,;:]|$)|[!?](?![\\s!?]|$)"
        + "|[^\\s.,;:!?'\"()\\[\\]\\{\\}<>])+|/)?"
    private static let bare = NPattern(
        "^(?:https?|ftp)://(?:[^\\s/@()\\[\\]<>]{1,50}@)?(?:\(word)\\.){0,10}\(word)(?::\\d{1,5})?" + path)
    private static let mail = NPattern(
        "(?<![^\\s\"(<>])(?:mailto:)?[a-z0-9!#$%&'*+/=?^_`\\{|\\}~-](?:[a-z0-9!#$%&'*+/=?^_`\\{|\\}~.-]{0,62}"
            + "[a-z0-9!#$%&'*+/=?^_`\\{|\\}~-])?@(?:\(word)\\.){1,4}\(word)(?![\\p{L}\\p{N}_-])")

    /// The length of the bare address `text` starts with, 0 for none.
    static func bareLength(_ text: String) -> Int {
        bare.first(text)?.length ?? 0
    }

    /// The mail addresses in `text`, in UTF-16 units.
    static func mails(_ text: String) -> [Range<Int>] {
        guard text.utf8.contains(UInt8(ascii: "@")) else {
            return []
        }
        return mail.all(text).map { $0.location..<($0.location + $0.length) }
    }
}
