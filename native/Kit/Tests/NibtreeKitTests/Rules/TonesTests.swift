import Testing

@testable import NibtreeKit

/// The cases of `tones.test.ts`.
@Suite("Tones of files")
struct TonesTests {
    private func tones(_ files: [FileStatus]) -> [String: FileTone] {
        Dictionary(uniqueKeysWithValues: FileTones.tones(files).map { ($0.key.path, $0.value) })
    }

    @Test("marks files and every folder above them")
    func folders() {
        let tones = tones([Samples.file("src/lib/a.ts")])
        #expect(tones == ["src/lib/a.ts": .modified, "src/lib": .modified, "src": .modified])
    }

    @Test("a folder has the strongest tone in it")
    func strongest() {
        let tones = tones([
            Samples.file("src/new.ts", unstaged: .untracked),
            Samples.file("src/x.ts", unstaged: nil, conflicted: true),
            Samples.file("docs/a.md", unstaged: .untracked),
        ])
        #expect(tones["src/new.ts"] == .added)
        #expect(tones["src"] == .conflict)
        #expect(tones["docs"] == .added)
    }

    @Test("a staged new file counts as added")
    func stagedNew() {
        #expect(tones([Samples.file("a.ts", staged: .added, unstaged: nil)]) == ["a.ts": .added])
    }

    @Test("letters and what they mean")
    func letters() {
        let marks = FileTones.marks([
            Samples.file("untracked.ts", unstaged: .untracked), Samples.file("added.ts", staged: .added, unstaged: nil),
            Samples.file("added-then-edited.ts", staged: .added), Samples.file("modified.ts"),
            Samples.file("gone.ts", unstaged: .deleted),
            Samples.file("staged-delete.ts", staged: .deleted, unstaged: nil),
            Samples.file("moved.ts", staged: .renamed, unstaged: nil, origPath: "old.ts"),
            Samples.file("both.ts", unstaged: nil, conflicted: true), Samples.file("link", unstaged: .typechange),
        ])
        let letters = Dictionary(uniqueKeysWithValues: marks.map { ($0.key.path, $0.value.letter) })
        #expect(
            letters == [
                "untracked.ts": "U", "added.ts": "A", "added-then-edited.ts": "A", "modified.ts": "M", "gone.ts": "D",
                "staged-delete.ts": "D", "moved.ts": "R", "both.ts": "C", "link": "T",
            ])
        #expect(marks[PathKey("moved.ts")]?.title == "Renamed (staged), from old.ts")
        #expect(marks[PathKey("added-then-edited.ts")]?.title == "Added (staged), modified (not staged)")
        #expect(marks[PathKey("link")]?.title == "Type changed (not staged)")
        #expect(marks[PathKey("both.ts")]?.title == "Conflicted")
        #expect(marks[PathKey("gone.ts")]?.tone == .deleted)
    }

    @Test("groups deleted files by their folder")
    func deleted() {
        let folders = FileTones.deletedByFolder([
            Samples.file("CHANGELOG.md", unstaged: .deleted),
            Samples.file("docs/old.md", staged: .deleted, unstaged: nil), Samples.file("docs/kept.md"),
        ])
        #expect(
            folders == [
                PathKey(""): Samples.keys(["CHANGELOG.md"]), PathKey("docs"): Samples.keys(["docs/old.md"]),
            ])
    }

    // MARK: Random files

    private func randomFiles(_ numbers: inout SeededNumbers, _ count: Int) -> [FileStatus] {
        let parts = ["a", "b", "src", "lib", "x.ts", "y.md"]
        let kinds: [ChangeKind?] = [nil, .modified, .added, .deleted, .renamed, .untracked]
        return (0..<count).map { _ in
            let depth = 1 + numbers.next(below: 4)
            var path = (0..<depth).map { _ in parts[numbers.next(below: parts.count)] }.joined(separator: "/")
            if numbers.next(below: 15) == 0 {
                path += "/"
            }
            return Samples.file(
                path, staged: kinds[numbers.next(below: kinds.count - 1)], unstaged: kinds[numbers.next(below: 6)],
                conflicted: numbers.next(below: 20) == 0, origPath: numbers.next(below: 10) == 0 ? "old/name.ts" : nil)
        }
    }

    /// Every folder above every file, without an early end.
    private func plainTones(_ files: [FileStatus]) -> [PathKey: FileTone] {
        var tones: [PathKey: FileTone] = [:]
        for file in files {
            let tone = FileTones.tone(of: file)
            var path = file.path
            while !path.isEmpty {
                let key = PathKey(path)
                tones[key] = [tones[key], tone].compactMap { $0 }.max { $0.rawValue < $1.rawValue }
                path = FilePath.split(path).directory
            }
        }
        return tones
    }

    @Test("gives the same tones as a pass over every folder")
    func random() {
        for seed in 1...300 {
            var numbers = SeededNumbers(seed)
            let files = randomFiles(&numbers, 1 + seed % 60)
            #expect(FileTones.tones(files) == plainTones(files), "seed \(seed)")
        }
    }

    @Test("several repositories answer like all their files in one list")
    func workspace() {
        for seed in 1...200 {
            var numbers = SeededNumbers(seed)
            let roots = ["/w", "/w/a", "/w/b/lib", "/other"].prefix(1 + seed % 4)
            var all: [FileStatus] = []
            var repos: [RepoTones] = []
            for root in roots {
                let files = randomFiles(&numbers, numbers.next(below: 30))
                repos.append(RepoTones(files, repoRoot: root))
                all += files.filter { !$0.path.hasSuffix("/") }.map { file in
                    Samples.file(
                        "\(root)/\(file.path)", staged: file.staged, unstaged: file.unstaged,
                        conflicted: file.conflicted, origPath: file.origPath.map { "\(root)/\($0)" })
                }
            }
            let (tones, marks) = (FileTones.tones(all), FileTones.marks(all))
            let deleted = FileTones.deletedByFolder(all)
            let workspace = WorkspaceTones(repos: repos)
            let keys = Set(tones.keys).union(marks.keys).union(deleted.keys).union(Samples.keys(["/w", "/nothing"]))
            for key in keys {
                #expect(workspace.tone(of: key.path) == tones[key], "seed \(seed) \(key.path)")
                #expect(workspace.mark(of: key.path) == marks[key], "seed \(seed) \(key.path)")
                #expect(workspace.deleted(in: key.path) == deleted[key] ?? [], "seed \(seed) \(key.path)")
            }
        }
    }

    @Test("on a Mac a name with an accent is also found as git writes it, elsewhere only by its bytes")
    func accents() {
        // The repository's own name is as the disk has it.
        let root = "/w/repo\u{301}"
        let onDisk = "\(root)/ordner e\u{301}/cafe\u{301}.txt"
        let changed = [
            Samples.file("ordner \u{E9}/caf\u{E9}.txt", unstaged: .untracked),
            Samples.file("ordner \u{E9}/weg.txt", unstaged: .deleted),
        ]
        let look = { (isMac: Bool) in
            WorkspaceTones(repos: [RepoTones(changed, repoRoot: root, composesNames: isMac)])
        }
        #expect(look(true).mark(of: onDisk)?.letter == "U")
        #expect(look(true).tone(of: "\(root)/ordner e\u{301}") == .added)
        #expect(look(true).deleted(in: "\(root)/ordner e\u{301}").count == 1)
        #expect(look(true).tone(of: "\(root)/cafe\u{301}.txt") == nil)
        #expect(look(false).mark(of: onDisk) == nil)
        #expect(look(false).mark(of: "\(root)/ordner \u{E9}/caf\u{E9}.txt")?.letter == "U")
    }
}
