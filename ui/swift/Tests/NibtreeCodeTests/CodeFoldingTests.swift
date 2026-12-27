import NibtreeCode
import Testing

/// What has a fold arrow, and what it hides: the samples against the current app.
@Suite("Folding")
struct CodeFoldingTests {
    /// `6:46 10:0` for each line that folds.
    private func folds(_ source: NCodeSource, _ language: NCodeLanguage) -> [(line: Int, words: String)] {
        var folding = NCodeFolding()
        return source.starts.indices.compactMap { line in
            folding.fold(ofLine: line, of: source, language, tabSize: 4).map {
                (line + 1, "\(place($0.lowerBound, source)) \(place($0.upperBound, source))")
            }
        }
    }

    private func place(_ place: Int, _ source: NCodeSource) -> String {
        let line = (source.starts.lastIndex { $0 <= place }) ?? 0
        return "\(line + 1):\(place - source.starts[line])"
    }

    private func words(_ text: String, _ language: NCodeLanguage) -> [String] {
        folds(NCodeSource(text, of: language), language).map(\.words)
    }

    @Test("every fold of a sample is the web's", arguments: Sample.all)
    func samples(sample: Sample) throws {
        let source = NCodeSource(try sample.source(), of: sample.language)
        let own = folds(source, sample.language).filter { !sample.knownFolds.contains($0.line) }.map(\.words)
        let web = try sample.webFolds().filter { words in
            !sample.knownFolds.contains(Int(words.prefix { $0 != ":" }) ?? 0)
        }
        #expect(own == web)
    }

    @Test("the arrows are where something folds, also when only some lines are asked for", arguments: Sample.all)
    func arrows(sample: Sample) throws {
        let source = NCodeSource(try sample.source(), of: sample.language)
        let lines = 0..<source.starts.count
        var (one, other) = (NCodeFolding(), NCodeFolding())
        let all = one.foldable(in: lines, of: source, sample.language, tabSize: 4)
        for line in folds(source, sample.language).map({ $0.line - 1 }) {
            #expect(all.contains(line))
        }
        let parts = [70..<200, 20..<70, 0..<20].reversed().flatMap {
            other.foldable(in: $0, of: source, sample.language, tabSize: 4)
        }
        #expect(parts == all.filter { $0 < 200 })
    }

    @Test("Collapse All takes the outermost, and goes on behind each", arguments: Sample.all)
    func every(sample: Sample) throws {
        let source = NCodeSource(try sample.source(), of: sample.language)
        var folding = NCodeFolding()
        var (line, wanted): (Int, [Range<Int>]) = (0, [])
        while line < source.starts.count {
            if let fold = folding.fold(ofLine: line, of: source, sample.language, tabSize: 4) {
                wanted.append(fold)
                line = source.starts.lastIndex { $0 <= fold.upperBound } ?? line
            }
            line += 1
        }
        #expect(NCodeFolding.all(in: source, sample.language, tabSize: 4) == wanted)
    }

    @Test("a language without a grammar on the web, and plain text, have none")
    func none() {
        #expect(words("fun a() {\n  b\n}\n", .kotlin).isEmpty)
        #expect(words("a {\n  b\n}\n", .plain).isEmpty)
        #expect(words("", .ts).isEmpty)
        #expect(NCodeFolding.all(in: NCodeSource("", of: .ts), .ts, tabSize: 4).isEmpty)
    }

    @Test("names, places in a list and brackets in texts do not fold")
    func others() {
        #expect(words("import {\n  a,\n} from 'b';\n", .ts).isEmpty)
        #expect(words("const {\n  a,\n} = b;\n", .ts).isEmpty)
        #expect(words("a[\n0]\n", .ts).isEmpty)
        #expect(words("a = '{'; // {\n}\n", .ts).isEmpty)
        #expect(words("f(\n  a,\n)\n", .ts).isEmpty)
    }

    @Test("the block behind else has an arrow of its own")
    func behind() {
        #expect(words("if (a) {\n  b\n} else {\n  c\n}\n", .ts) == ["1:8 3:0", "3:8 5:0"])
    }

    @Test("Python: a body, a long text and a list, without comments that follow")
    func python() {
        let text = "def a():\n    \"\"\"One\n  two\n    \"\"\"\n    b = [\n1,\n    ]\n    # c\n\n# d\nx = 1\n"
        #expect(words(text, .python) == ["1:8 7:5", "2:10 4:7", "5:9 7:4"])
    }

    @Test("YAML: a list right under its key")
    func yaml() {
        #expect(words("a:\n- b\n- c: 1\n  d: 2\ne: 3\n", .yaml) == ["1:2 4:6", "3:6 4:6"])
    }

    @Test("Markdown: a heading goes to the next of its level, and code in a fence is none")
    func markdown() {
        let text = "# A\n\none\n\n## B\n\n```sh\n# not\n```\n\n# C\nend\n"
        #expect(words(text, .md) == ["1:3 9:3", "5:4 9:3", "7:5 9:3", "11:3 12:3"])
    }

    @Test("an edit lets go of what is known below it")
    func forget() {
        let source = NCodeSource(String(repeating: "{\n}\n", count: 200), of: .ts)
        var folding = NCodeFolding()
        let lines = folding.foldable(in: 390..<400, of: source, .ts, tabSize: 4)
        #expect(lines == [390, 392, 394, 396, 398])
        #expect(folding.count == 7)
        folding.forget(from: 130)
        #expect(folding.count == 3)
    }
}
