/// JavaScript's `encodeURIComponent` and `decodeURIComponent`, which tab paths of the current app are written with.
enum PercentCode {
    private static let plain = Set(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()".utf8)
    private static let digits = Array("0123456789ABCDEF".utf8)

    static func encoded(_ text: String) -> String {
        var bytes: [UInt8] = []
        for byte in text.utf8 {
            if plain.contains(byte) {
                bytes.append(byte)
            } else {
                bytes += [UInt8(ascii: "%"), digits[Int(byte >> 4)], digits[Int(byte & 15)]]
            }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Nil when the text is not one that was encoded.
    static func decoded(_ text: String) -> String? {
        var bytes: [UInt8] = []
        var rest = Array(text.utf8)[...]
        while let byte = rest.popFirst() {
            guard byte == UInt8(ascii: "%") else {
                bytes.append(byte)
                continue
            }
            guard let high = rest.popFirst().flatMap({ value(of: $0) }),
                let low = rest.popFirst().flatMap({ value(of: $0) })
            else {
                return nil
            }
            bytes.append(high << 4 | low)
        }
        return String(validating: bytes)
    }

    private static func value(of digit: UInt8) -> UInt8? {
        digits.firstIndex(of: digit >= UInt8(ascii: "a") && digit <= UInt8(ascii: "f") ? digit - 32 : digit)
            .map { UInt8($0) }
    }
}

extension String {
    /// Nil for bytes that are no UTF-8, which `String(decoding:as:)` would replace. The standard library's own needs
    /// macOS 15.
    fileprivate init?(validating bytes: [UInt8]) {
        let text = String(decoding: bytes, as: UTF8.self)
        guard text.utf8.elementsEqual(bytes) else {
            return nil
        }
        self = text
    }
}
