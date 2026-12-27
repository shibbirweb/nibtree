/// The languages an editor colors: the web's `CodeLanguage`. Svelte is read as HTML, as on the web, and C as C++.
/// JavaScript may hold tags, TypeScript only as `tsx`.
public enum NCodeLanguage: String, CaseIterable, Sendable {
    case plain, ts, js, svelte, html, css, json, md, python, rust
    case php, yaml, sql, go, java, xml, cpp
    case kotlin, csharp, swift, ruby, shell, toml, dockerfile, tsx
}
