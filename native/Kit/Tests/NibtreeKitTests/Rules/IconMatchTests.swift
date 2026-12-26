import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `iconMatch.test.ts`.
@Suite("Icons by file name")
struct IconMatchTests {
    private func map(_ json: String) -> IconMap { IconMap(json: Data(json.utf8)) }

    private var sample: IconMap {
        map(
            """
            {"source": "test", "file": "file", "lightExtensions": {"md": "markdown_light"}, "lightNames": {},
             "extensions": {"ts": "typescript", "spec.ts": "test-ts", "md": "markdown"},
             "names": {"readme.md": "readme", "package.json": "nodejs"}}
            """)
    }

    private func icon(_ fileName: String, in map: IconMap, isLight: Bool = false) -> String {
        map.icon(for: fileName, isLight: isLight)
    }

    @Test("the whole name first, without case, then the longest extension")
    func names() {
        #expect(icon("README.md", in: sample) == "readme")
        #expect(icon("package.json", in: sample) == "nodejs")
        #expect(icon("app.spec.ts", in: sample) == "test-ts")
        #expect(icon("App.TS", in: sample) == "typescript")
        #expect(icon("日本語 é.🌱.md", in: sample) == "markdown")
    }

    @Test("light icons only in a light theme")
    func light() {
        #expect(icon("notes.md", in: sample, isLight: true) == "markdown_light")
        #expect(icon("notes.md", in: sample) == "markdown")
        #expect(icon("README.md", in: sample, isLight: true) == "readme")
    }

    @Test("anything else is a plain file", arguments: [
        "unknown.xyz", "noextension", "trailing.", "", "constructor", "x.toString", ".", "..",
    ])
    func others(fileName: String) {
        #expect(icon(fileName, in: sample) == "file")
    }

    @Test("a damaged map gives plain icons, and keeps what is right in it")
    func damaged() {
        for json in ["null", "", "[1]", "{"] {
            #expect(map(json) == IconMap())
        }
        let partly = map(
            #"{"file":"file","extensions":{"ts":"typescript","js":5,"md":""},"names":[1],"lightNames":"x"}"#)
        #expect(partly.names.isEmpty && partly.lightNames.isEmpty)
        #expect(icon("a.ts", in: partly) == "typescript")
        #expect(icon("a.js", in: partly) == "file")
        #expect(icon("a.md", in: partly) == "file")
    }

    @Test("a name that is no file of the set gives the plain icon")
    func unsafeNames() {
        let bad = map(#"{"file":"../x","extensions":{"a":"code","b":"code pink","c":"é gray","d":"code blue more"}}"#)
        let icon = { (fileName: String, set: FileIconMode) in FileIcon(fileName, map: bad, of: set, isLight: false) }
        #expect(icon("x", .material) == .picture("file"))
        #expect(icon("x", .minimal) == .glyph("file", .gray))
        #expect(icon("x.a", .minimal) == .glyph("file", .gray))
        #expect(icon("x.b", .minimal) == .glyph("code", .gray))
        #expect(icon("x.c", .minimal) == .glyph("file", .gray))
        #expect(icon("x.d", .minimal) == .glyph("code", .blue))
        #expect(icon("x.a", .off) == nil)
    }

    // MARK: The sets of the app

    private func set(_ name: String) throws -> (map: IconMap, pictures: Set<String>) {
        let folder = Samples.iconSets.appendingPathComponent(name)
        let map = IconMap(json: try Data(contentsOf: folder.appendingPathComponent("map.json")))
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        return (map, Set(files.filter { $0.hasSuffix(".svg") }.map { String($0.dropLast(4)) }))
    }

    @Test("Material knows the common types and has a picture for every icon it names")
    func material() throws {
        let (map, pictures) = try set("material")
        let common = [
            "index.php": "php", "main.ts": "typescript", "lib.rs": "rust", "App.svelte": "svelte",
            "Dockerfile": "docker", "whatever.unknown": "file",
        ]
        for (fileName, name) in common {
            #expect(icon(fileName, in: map) == name)
        }
        #expect(map.icons == pictures)
        for name in map.icons {
            let only = self.map(#"{"file":"\#(name)"}"#)
            #expect(FileIcon("x", map: only, of: .material, isLight: false) == .picture(name))
        }
    }

    @Test("Minimal gives a glyph and a color")
    func minimal() throws {
        let (map, _) = try set("minimal")
        #expect(icon("main.rs", in: map) == "code orange")
        #expect(icon("package-lock.json", in: map) == "lock gray")
        #expect(icon(".env.local", in: map) == "key yellow")
        #expect(icon("backup.tar.gz", in: map) == "archive orange")
        #expect(icon("whatever.unknown", in: map) == "file gray")
    }
}

/// What `minimalSource.test.ts` checks of the files that are made: every icon of the map can be drawn here.
@Suite("The Minimal set")
struct MinimalSourceTests {
    private let folder = Samples.iconSets.appendingPathComponent("minimal")

    @Test("the map names only glyphs that have a picture, and colors that have a token")
    func glyphs() throws {
        let map = IconMap(json: try Data(contentsOf: folder.appendingPathComponent("map.json")))
        #expect(map.icons.count > 10)
        for icon in map.icons {
            let words = icon.split(separator: " ").map { String($0) }
            try #require(words.count == 2, "\(icon)")
            #expect(FileIconTone(rawValue: words[1]) != nil, "\(icon)")
            let picture = folder.appendingPathComponent("\(words[0]).svg").path
            #expect(FileManager.default.fileExists(atPath: picture), "\(icon)")
        }
    }

    @Test("each color is the one of minimal.css")
    func colors() throws {
        let css = try String(contentsOf: folder.appendingPathComponent("minimal.css"), encoding: .utf8)
        for tone in FileIconTone.allCases {
            // "termBlue" is "--term-blue".
            let name = tone.token.reduce(into: "--") { name, letter in
                name += letter.isUppercase ? "-\(letter.lowercased())" : String(letter)
            }
            #expect(css.contains(".fi-t-\(tone.rawValue){background-color:var(\(name))}"), "\(tone)")
        }
        #expect(css.components(separatedBy: ".fi-t-").count - 1 == FileIconTone.allCases.count)
    }
}
