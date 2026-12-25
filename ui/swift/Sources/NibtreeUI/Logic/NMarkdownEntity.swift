/// The characters HTML names, such as `&copy;`: the ones people write, not all two thousand.
enum NMarkdownEntity {
    static let names: [String: UInt32] = [
        "amp": 0x26, "lt": 0x3C, "gt": 0x3E, "quot": 0x22, "apos": 0x27, "nbsp": 0xA0, "iexcl": 0xA1, "cent": 0xA2,
        "pound": 0xA3, "curren": 0xA4, "yen": 0xA5, "brvbar": 0xA6, "sect": 0xA7, "uml": 0xA8, "copy": 0xA9,
        "ordf": 0xAA, "laquo": 0xAB, "not": 0xAC, "shy": 0xAD, "reg": 0xAE, "macr": 0xAF, "deg": 0xB0,
        "plusmn": 0xB1, "sup2": 0xB2, "sup3": 0xB3, "acute": 0xB4, "micro": 0xB5, "para": 0xB6, "middot": 0xB7,
        "cedil": 0xB8, "sup1": 0xB9, "ordm": 0xBA, "raquo": 0xBB, "frac14": 0xBC, "frac12": 0xBD, "frac34": 0xBE,
        "iquest": 0xBF, "Agrave": 0xC0, "Aacute": 0xC1, "Acirc": 0xC2, "Atilde": 0xC3, "Auml": 0xC4, "Aring": 0xC5,
        "AElig": 0xC6, "Ccedil": 0xC7, "Egrave": 0xC8, "Eacute": 0xC9, "Ecirc": 0xCA, "Euml": 0xCB, "Igrave": 0xCC,
        "Iacute": 0xCD, "Icirc": 0xCE, "Iuml": 0xCF, "ETH": 0xD0, "Ntilde": 0xD1, "Ograve": 0xD2, "Oacute": 0xD3,
        "Ocirc": 0xD4, "Otilde": 0xD5, "Ouml": 0xD6, "times": 0xD7, "Oslash": 0xD8, "Ugrave": 0xD9, "Uacute": 0xDA,
        "Ucirc": 0xDB, "Uuml": 0xDC, "Yacute": 0xDD, "THORN": 0xDE, "szlig": 0xDF, "agrave": 0xE0, "aacute": 0xE1,
        "acirc": 0xE2, "atilde": 0xE3, "auml": 0xE4, "aring": 0xE5, "aelig": 0xE6, "ccedil": 0xE7, "egrave": 0xE8,
        "eacute": 0xE9, "ecirc": 0xEA, "euml": 0xEB, "igrave": 0xEC, "iacute": 0xED, "icirc": 0xEE, "iuml": 0xEF,
        "eth": 0xF0, "ntilde": 0xF1, "ograve": 0xF2, "oacute": 0xF3, "ocirc": 0xF4, "otilde": 0xF5, "ouml": 0xF6,
        "divide": 0xF7, "oslash": 0xF8, "ugrave": 0xF9, "uacute": 0xFA, "ucirc": 0xFB, "uuml": 0xFC, "yacute": 0xFD,
        "thorn": 0xFE, "yuml": 0xFF, "OElig": 0x152, "oelig": 0x153, "Scaron": 0x160, "scaron": 0x161, "Yuml": 0x178,
        "Gamma": 0x393, "Delta": 0x394, "Theta": 0x398, "Lambda": 0x39B, "Pi": 0x3A0, "Sigma": 0x3A3, "Phi": 0x3A6,
        "Psi": 0x3A8, "Omega": 0x3A9, "alpha": 0x3B1, "beta": 0x3B2, "gamma": 0x3B3, "delta": 0x3B4,
        "epsilon": 0x3B5, "eta": 0x3B7, "theta": 0x3B8, "lambda": 0x3BB, "mu": 0x3BC, "pi": 0x3C0, "rho": 0x3C1,
        "sigma": 0x3C3, "tau": 0x3C4, "phi": 0x3C6, "psi": 0x3C8, "omega": 0x3C9, "ensp": 0x2002, "emsp": 0x2003,
        "thinsp": 0x2009, "zwnj": 0x200C, "zwj": 0x200D, "ndash": 0x2013, "mdash": 0x2014, "lsquo": 0x2018,
        "rsquo": 0x2019, "sbquo": 0x201A, "ldquo": 0x201C, "rdquo": 0x201D, "bdquo": 0x201E, "dagger": 0x2020,
        "Dagger": 0x2021, "bull": 0x2022, "hellip": 0x2026, "permil": 0x2030, "prime": 0x2032, "Prime": 0x2033,
        "lsaquo": 0x2039, "rsaquo": 0x203A, "euro": 0x20AC, "trade": 0x2122, "larr": 0x2190, "uarr": 0x2191,
        "rarr": 0x2192, "darr": 0x2193, "harr": 0x2194, "lArr": 0x21D0, "rArr": 0x21D2, "hArr": 0x21D4,
        "forall": 0x2200, "part": 0x2202, "exist": 0x2203, "empty": 0x2205, "isin": 0x2208, "sum": 0x2211,
        "minus": 0x2212, "radic": 0x221A, "infin": 0x221E, "cap": 0x2229, "cup": 0x222A, "int": 0x222B,
        "asymp": 0x2248, "ne": 0x2260, "equiv": 0x2261, "le": 0x2264, "ge": 0x2265, "check": 0x2713, "cross": 0x2717,
        "star": 0x2606, "starf": 0x2605, "hearts": 0x2665, "num": 0x23, "ast": 0x2A, "lowbar": 0x5F, "lbrack": 0x5B,
        "rbrack": 0x5D, "lbrace": 0x7B, "rbrace": 0x7D, "vert": 0x7C, "verbar": 0x7C, "grave": 0x60, "bsol": 0x5C,
        "sol": 0x2F, "colon": 0x3A, "semi": 0x3B, "comma": 0x2C, "period": 0x2E, "excl": 0x21, "quest": 0x3F,
        "dollar": 0x24, "percnt": 0x25, "commat": 0x40, "lpar": 0x28, "rpar": 0x29, "plus": 0x2B, "equals": 0x3D,
        "Hat": 0x5E, "Tab": 0x9, "NewLine": 0xA,
    ]

    /// The character of the `&...;` at `start`, or nil when it names none.
    static func at(_ start: Int, in units: [UInt16]) -> (text: String, end: Int)? {
        var end = start + 1
        while end < units.count, end - start < 34, units[end] != UInt16(ascii: ";") {
            end += 1
        }
        guard end < units.count, units[end] == UInt16(ascii: ";"), end > start + 1 else {
            return nil
        }
        let name = String(decoding: units[(start + 1)..<end], as: UTF16.self)
        if name.hasPrefix("#") {
            let digits = name.dropFirst()
            let hex = digits.first == "x" || digits.first == "X"
            let number = hex ? digits.dropFirst() : digits
            let isNumber = number.allSatisfy { hex ? $0.isHexDigit && $0.isASCII : $0.isASCII && $0.isNumber }
            guard !number.isEmpty, number.count <= (hex ? 6 : 7), isNumber,
                let code = UInt32(number, radix: hex ? 16 : 10)
            else {
                return nil
            }
            return (text(code), end + 1)
        }
        return names[name].map { (text($0), end + 1) }
    }

    /// The character, or the replacement one for a code HTML does not allow.
    private static func text(_ code: UInt32) -> String {
        let isControl = code < 9 || code == 0xB || (0xE...0x1F).contains(code) || (0x7F...0x9F).contains(code)
        let scalar = isControl ? nil : Unicode.Scalar(code)
        return String(Character(scalar ?? "\u{FFFD}"))
    }
}
