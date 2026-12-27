/// What a file's name says about what is in it (`src/lib/editor/languages.ts`).
public enum FileLanguage {
    /// The grammars that color code. A part of the plan that brings one to the library adds it here.
    public enum Grammar: String, CaseIterable, Sendable {
        case typescript, tsx, javascript, svelte, html, css, json, markdown, python, rust
        case php, yaml, sql, go, java, xml, cpp
        case kotlin, csharp, swift, ruby, shell, toml, dockerfile
    }

    /// The language's name, for the status bar.
    public static func name(of filePath: String) -> String {
        key(of: filePath).flatMap { names[$0] } ?? "Plain Text"
    }

    /// Nil for a file without colors.
    public static func grammar(of filePath: String) -> Grammar? {
        key(of: filePath).flatMap { grammars[$0] }
    }

    /// Files that can be shown as a page.
    public static func isMarkdown(_ filePath: String) -> Bool {
        ending(of: filePath).map { ["md", "markdown", "mdx"].contains($0) } ?? false
    }

    /// Pictures and PDFs, which have a view of their own (`src/lib/views/files/mediaPreview.ts`).
    public static func isMedia(_ filePath: String) -> Bool {
        let endings = ["png", "jpg", "jpeg", "gif", "webp", "bmp", "ico", "avif", "pdf"]
        return ending(of: filePath).map { endings.contains($0) } ?? false
    }

    private static func ending(of filePath: String) -> String? {
        let name = FilePath.split(filePath).name.utf8
        guard let dot = name.lastIndex(of: UInt8(ascii: ".")), dot > name.startIndex else {
            return nil
        }
        return String(decoding: name[name.index(after: dot)...], as: UTF8.self).lowercased()
    }

    /// Its special name, else its ending, also of a name that starts with the dot.
    private static func key(of filePath: String) -> String? {
        let name = FilePath.split(filePath).name.lowercased()
        if let special = files[name] {
            return special
        }
        if name.hasPrefix("dockerfile.") {
            return "dockerfile"
        }
        return name.utf8.lastIndex(of: UInt8(ascii: ".")).map { dot in
            String(decoding: name.utf8[name.utf8.index(after: dot)...], as: UTF8.self)
        }
    }

    private static let files = [
        "dockerfile": "dockerfile", "containerfile": "dockerfile", "gemfile": "rb", "rakefile": "rb",
        "podfile": "rb", "vagrantfile": "rb",
    ]

    private static func table<Value>(_ groups: [(Value, [String])]) -> [String: Value] {
        Dictionary(
            groups.flatMap { group in group.1.map { ($0, group.0) } }, uniquingKeysWith: { first, _ in first })
    }

    private static let names: [String: String] = table([
        ("JavaScript", ["js", "mjs", "cjs"]), ("JavaScript JSX", ["jsx"]), ("TypeScript", ["ts", "mts", "cts"]),
        ("TypeScript JSX", ["tsx"]), ("Rust", ["rs"]), ("PHP", ["php"]), ("HTML", ["html", "htm"]),
        ("Vue", ["vue"]), ("Svelte", ["svelte"]), ("Blade", ["blade"]), ("CSS", ["css"]), ("SCSS", ["scss"]),
        ("Less", ["less"]), ("JSON", ["json", "lock"]), ("JSON with Comments", ["jsonc"]),
        ("Markdown", ["md", "markdown"]), ("Python", ["py"]), ("YAML", ["yml", "yaml"]), ("SQL", ["sql"]),
        ("Go", ["go"]), ("Java", ["java"]), ("Kotlin", ["kt", "kts"]), ("Swift", ["swift"]),
        ("Ruby", ["rb", "rake", "gemspec"]),
        ("Shell Script", ["sh", "bash", "zsh", "bashrc", "zshrc", "bash_profile", "zprofile", "zshenv", "profile"]),
        ("Batch", ["bat"]), ("TOML", ["toml"]), ("XML", ["xml", "xsd", "xsl", "xslt", "plist"]), ("SVG", ["svg"]),
        ("Dockerfile", ["dockerfile"]), ("C", ["c", "h"]), ("C++", ["cpp", "cc", "cxx", "hpp", "hh", "hxx"]),
        ("C#", ["cs"]), ("Plain Text", ["txt"]),
    ])

    private static let grammars: [String: Grammar] = table([
        (.javascript, ["js", "mjs", "cjs", "jsx"]), (.typescript, ["ts", "mts", "cts"]), (.tsx, ["tsx"]),
        (.rust, ["rs"]),
        (.html, ["html", "htm", "vue", "blade"]), (.svelte, ["svelte"]), (.css, ["css", "scss", "less"]),
        (.json, ["json", "jsonc", "lock"]), (.markdown, ["md", "markdown"]), (.python, ["py"]),
        (.php, ["php"]), (.yaml, ["yml", "yaml"]), (.sql, ["sql"]), (.go, ["go"]), (.java, ["java"]),
        (.xml, ["xml", "xsd", "xsl", "xslt", "plist", "svg"]),
        (.cpp, ["c", "h", "cpp", "cc", "cxx", "hpp", "hh", "hxx"]),
        (.kotlin, ["kt", "kts"]), (.csharp, ["cs"]), (.swift, ["swift"]), (.ruby, ["rb", "rake", "gemspec"]),
        (.shell, ["sh", "bash", "zsh", "bashrc", "zshrc", "bash_profile", "zprofile", "zshenv", "profile"]),
        (.toml, ["toml"]), (.dockerfile, ["dockerfile"]),
    ])
}
