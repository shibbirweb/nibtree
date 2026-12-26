import Testing

@testable import NibtreeKit

/// The cases of `fileNames.test.ts`.
@Suite("Names of files")
struct FileNamesTests {
    private let create = FileNames(isNested: true, taken: ["cart.ts", "lib"], folderLabel: "src")
    private let rename = FileNames(
        isNested: false, taken: ["cart.ts", "lib"], folderLabel: "src", current: "cart.ts")

    /// Each code of the shared table as the question words it.
    private func matches(_ problem: String?, _ code: String) -> Bool {
        switch code {
        case "ok": problem == nil
        case "empty": problem == "Enter a name"
        case "dot": problem?.hasSuffix("is not a valid name") ?? false
        case "slash": problem == "A name cannot contain /"
        case "emptyPart": problem == "Each part between slashes needs a name"
        case "nullChar": problem == "A name cannot contain a null character"
        case "tooLong": problem == "The name is too long"
        default: false
        }
    }

    @Test("accepts plain and nested new names")
    func accepts() {
        for name in ["pricing.ts", "lib/money.ts", "  spaced.ts "] {
            #expect(create.problem(with: name) == nil, "\(name)")
        }
    }

    @Test("explains empty, dot and slash problems")
    func explains() {
        #expect(create.problem(with: "   ") == "Enter a name")
        #expect(create.problem(with: "..") == "\"..\" is not a valid name")
        #expect(create.problem(with: "lib/./x.ts") == "\".\" is not a valid name")
        #expect(create.problem(with: "lib//x.ts") == "Each part between slashes needs a name")
        #expect(create.problem(with: "/x.ts") == "Each part between slashes needs a name")
        #expect(rename.problem(with: "a/b.ts") == "A name cannot contain /")
        #expect(create.problem(with: "bad\0name") == "A name cannot contain a null character")
        #expect(create.problem(with: String(repeating: "x", count: 256)) == "The name is too long")
        // For a `String` this is no "/".
        #expect(rename.problem(with: "a/\u{301}b") == "A name cannot contain /")
    }

    @Test("refuses a name the folder has already, but not the current one or another case of it")
    func taken() {
        #expect(create.problem(with: "cart.ts") == "cart.ts already exists in src")
        #expect(create.problem(with: "lib") == "lib already exists in src")
        #expect(rename.problem(with: "cart.ts") == nil)
        #expect(rename.problem(with: "Cart.ts") == nil)
        #expect(rename.problem(with: "lib") == "lib already exists in src")
    }

    @Test("follows the table that the core reads too")
    func table() throws {
        let rules = try NameRules.read()
        #expect(rules.names.count > 20 && rules.taken.count > 5)
        for name in rules.names {
            let problem = FileNames(isNested: name.nested, taken: [], folderLabel: "src").problem(with: name.text)
            #expect(matches(problem, name.code), "\(name.name) \(name.code): \(problem ?? "fine")")
        }
        for one in rules.taken {
            let names = FileNames(
                isNested: one.nested ?? false, taken: Set(one.taken), folderLabel: "src", current: one.current,
                ignoresCase: one.ignoreCase)
            let expected = one.code == "taken" ? one.takenName.map { "\($0) already exists in src" } : nil
            #expect(names.problem(with: one.name) == expected, "\(one.name) in \(one.taken)")
        }
    }

    @Test("Rename selects a name without its extension, and all of a folder, a dot file or a name without a dot")
    func selection() {
        #expect(FileNames.selection(in: "cart.ts", isDir: false) == 0..<4)
        #expect(FileNames.selection(in: "archive.tar.gz", isDir: false) == 0..<11)
        #expect(FileNames.selection(in: "src.old", isDir: true) == 0..<7)
        #expect(FileNames.selection(in: ".gitignore", isDir: false) == 0..<10)
        #expect(FileNames.selection(in: "Makefile", isDir: false) == 0..<8)
        // In UTF-16 units, as a text field counts.
        #expect(FileNames.selection(in: "🎉.txt", isDir: false) == 0..<2)
    }

    @Test("a list of many names is cut after five")
    func list() {
        #expect(FileNames.list(["/w/a", "/w/b"]) == "a, b")
        #expect(FileNames.list((1...7).map { "/w/\($0)" }) == "1, 2, 3, 4, 5 and 2 more")
    }
}
