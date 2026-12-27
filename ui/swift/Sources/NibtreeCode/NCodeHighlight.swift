/// The languages code is colored in. Svelte is read as HTML, as on the web.
package enum NCodeHighlight {
    /// One ink per UTF-16 unit of `source`, whose lines end in "\n".
    package static func inks(_ source: String, of language: NCodeLanguage) -> [NCodeInk] {
        let sheet = NCodeSheet(source)
        let all = 0..<sheet.text.count
        switch language {
        case .plain: break
        case .ts: NCodeScript.paint(sheet, all, typed: true)
        case .js, .tsx: NCodeScript.paint(sheet, all, typed: language == .tsx, tags: true)
        case .html, .svelte: NCodeMarkup.paint(sheet, all, matching: true)
        case .css: NCodeStyles.paint(sheet, all)
        case .json: NCodeData.paint(sheet, all)
        case .md: NCodeMarkdown.paint(sheet, all)
        case .python: NCodePython.paint(sheet, all)
        case .rust: NCodeRust.paint(sheet, all)
        case .php: NCodePHP.paint(sheet, all)
        case .yaml: NCodeYAML.paint(sheet, all)
        case .sql: NCodeSQL.paint(sheet, all)
        case .go: NCodeGo.paint(sheet, all)
        case .java: NCodeJava.paint(sheet, all)
        case .xml: NCodeXML.paint(sheet, all)
        case .cpp: NCodeCpp.paint(sheet, all)
        case .kotlin: NCodeCurly.paint(sheet, all, .kotlin)
        case .csharp: NCodeCurly.paint(sheet, all, .csharp)
        case .swift: NCodeSwift.paint(sheet, all)
        case .ruby: NCodeRuby.paint(sheet, all)
        case .shell: NCodeShell.paint(sheet, all)
        case .toml: NCodeTOML.paint(sheet, all)
        case .dockerfile: NCodeDocker.paint(sheet, all)
        }
        return sheet.inks
    }
}
