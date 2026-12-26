import NibtreeCode

/// A grammar for the code blocks of a Markdown preview, as ui/web's `loadParser` returns one. The library's own are in
/// `known(_:)`; they are built in, so nothing loads and a first drawing is already highlighted.
public struct NCodeParser: Sendable {
    private enum Grammar {
        case language(NCodeView.Language)
        case styles
    }

    private let grammar: Grammar

    public init(_ language: NCodeView.Language) {
        grammar = .language(language)
    }

    private init(grammar: Grammar) {
        self.grammar = grammar
    }

    /// The library's grammar for a file extension, or nil when it has none.
    public static func known(_ fileExtension: String) -> NCodeParser? {
        switch fileExtension {
        case "ts": NCodeParser(.ts)
        case "js": NCodeParser(.js)
        case "html": NCodeParser(.html)
        case "md": NCodeParser(.md)
        case "css": NCodeParser(grammar: .styles)
        default: nil
        }
    }

    private func inks(_ code: String) -> [NCodeInk] {
        switch grammar {
        case .language(let language):
            return NCodeHighlight.inks(code, language: language)
        case .styles:
            return NCodeHighlight.inks(code, of: .css)
        }
    }

    /// Code as HTML with the web's `tok-*` spans.
    func html(_ code: String) -> String {
        let units = Array(code.utf16)
        let inks = inks(code)
        var html = ""
        var start = 0
        while start < units.count {
            let ink = inks[start]
            var end = start + 1
            while end < units.count, inks[end] == ink {
                end += 1
            }
            let text = NMarkdownWriter.escape(String(decoding: units[start..<end], as: UTF16.self))
            html += ink == .plain ? text : "<span class=\"\(ink.classes)\">\(text)</span>"
            start = end
        }
        return html
    }
}

extension NCodeInk {
    /// The classes of styles/code.css that draw it.
    var classes: String {
        var names: [String] =
            switch tone {
            case .plain: []
            case .keyword: ["tok-keyword"]
            case .constant: ["tok-atom"]
            case .symbol: ["tok-operator"]
            case .string: ["tok-string"]
            case .number: ["tok-number"]
            case .comment: ["tok-comment"]
            case .type: ["tok-typeName"]
            case .function: ["tok-function"]
            case .property: ["tok-propertyName"]
            case .meta: ["tok-meta"]
            case .invalid: ["tok-invalid"]
            case .tag: ["tok-typeName", "tok-tagName"]
            case .attribute: ["tok-propertyName", "tok-attributeName"]
            }
        if bold {
            names.append("tok-strong")
        }
        if italic, tone != .comment {
            names.append("tok-emphasis")
        }
        if underline {
            names.append("tok-link")
        }
        return names.joined(separator: " ")
    }
}

/// Highlights the fenced code of one preview: ui/web's `CodeHighlighter`. Results are kept while the document has them,
/// so an edit elsewhere costs a block nothing.
@MainActor
final class NMarkdownHighlighter {
    private struct Key: Hashable {
        let fileExtension: String
        let code: String
    }

    /// Longer blocks are plain: highlighting them would stall typing.
    static let longest = 100_000

    private var parsers: [String: NCodeParser?] = [:]
    private var cache: [Key: String] = [:]
    private var used: Set<Key> = []
    private var isOn = true

    /// The Syntax highlighting setting. Off, the grammars and the kept HTML are let go. Whether it changed.
    func turn(on: Bool) -> Bool {
        if on == isOn {
            return false
        }
        isOn = on
        parsers = [:]
        cache = [:]
        used = []
        return true
    }

    func html(_ code: String, language: String, loadParser: (String) -> NCodeParser?) -> String? {
        guard isOn, let fileExtension = Self.fileExtension(language), code.utf16.count <= Self.longest else {
            return nil
        }
        let key = Key(fileExtension: fileExtension, code: code)
        if let known = cache[key] {
            used.insert(key)
            return known
        }
        let parser: NCodeParser?
        if let known = parsers[fileExtension] {
            parser = known
        } else {
            parser = loadParser(fileExtension)
            parsers.updateValue(parser, forKey: fileExtension)
        }
        guard let html = parser?.html(code) else {
            return nil
        }
        cache[key] = html
        used.insert(key)
        return html
    }

    /// Called after each render: forgets the blocks that are gone.
    func sweep() {
        cache = cache.filter { used.contains($0.key) }
        used = []
    }

    /// The editor's file extension for a fence's language, or nil for plain text.
    static func fileExtension(_ language: String) -> String? {
        extensions[language.lowercased()]
    }

    private static let extensions: [String: String] = {
        let names: [String: [String]] = [
            "js": ["js", "javascript", "mjs", "cjs", "node"],
            "jsx": ["jsx"],
            "ts": ["ts", "typescript"],
            "tsx": ["tsx"],
            "rs": ["rust", "rs"],
            "php": ["php"],
            "html": ["html", "htm", "xhtml", "vue", "svelte"],
            "css": ["css", "scss", "less"],
            "json": ["json", "jsonc", "json5"],
            "md": ["md", "markdown"],
            "py": ["py", "python"],
            "yaml": ["yaml", "yml"],
            "sql": ["sql", "mysql", "postgresql", "sqlite"],
            "go": ["go", "golang"],
            "java": ["java"],
            "kt": ["kotlin", "kt"],
            "swift": ["swift"],
            "rb": ["ruby", "rb"],
            "sh": ["sh", "bash", "zsh", "shell", "console"],
            "toml": ["toml"],
            "xml": ["xml", "svg"],
            "dockerfile": ["dockerfile", "docker"],
            "c": ["c", "h"],
            "cpp": ["cpp", "c++"],
            "cs": ["cs", "csharp", "c#"],
        ]
        var extensions: [String: String] = [:]
        for (fileExtension, languages) in names {
            for language in languages {
                extensions[language] = fileExtension
            }
        }
        return extensions
    }()
}
