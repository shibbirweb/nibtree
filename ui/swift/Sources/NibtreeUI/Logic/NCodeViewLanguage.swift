// The languages and their colors are a target of their own, which Linux tests. Apps import only this library and still
// say `NCodeLanguage`. A typealias instead would be a second name, unclear wherever both modules are imported.
@_exported import NibtreeCode

extension NCodeHighlight {
    static func inks(_ source: String, language: NCodeView.Language) -> [NCodeInk] {
        inks(source, of: language.code)
    }
}

extension NCodeView.Language {
    var code: NCodeLanguage {
        switch self {
        case .svelte: .svelte
        case .html: .html
        case .ts: .ts
        case .js: .js
        case .md: .md
        case .plain: .plain
        }
    }
}
