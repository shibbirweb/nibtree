import Testing

@testable import NibtreeKit

/// The cases of `explorerLook.test.ts`.
@Suite("Rows of the Files panel")
struct ExplorerLookTests {
    private func look(
        _ path: String, isDir: Bool = false, ignored: Bool = false, deleted: Bool = false, tone: FileTone? = nil,
        mark: FileMark? = nil
    ) -> FileRowLook {
        let key = PathKey(path)
        let entry = TreeEntry(
            name: FilePath.split(path).name, path: path, isDir: isDir, ignored: ignored, deleted: deleted)
        let repo = RepoTones(tones: tone.map { [key: $0] } ?? [:], marks: mark.map { [key: $0] } ?? [:])
        return FileRowLook(
            entry, changes: WorkspaceTones(repos: [repo]), cutPaths: [PathKey("/w/cut.ts")],
            lfsPaths: [PathKey("/w/big.bin")], openPath: "/w/open.ts")
    }

    @Test("an unchanged file is plain, with its path as the tooltip")
    func plain() {
        let look = look("/w/a.ts")
        #expect(look.tone == nil)
        #expect(look.badge == nil)
        #expect(look.badgeTitle == nil)
        #expect(!look.hasDot && !look.isOpen && !look.isCut)
        #expect(look.title == "/w/a.ts")
    }

    @Test("a changed file has its tone and its letter")
    func changed() {
        let look = look("/w/a.ts", tone: .modified, mark: FileMark(tone: .modified, letter: "M", title: "Modified"))
        #expect(look.tone == .modified)
        #expect(look.badge == "M")
        #expect(look.badgeTitle == "Modified")
        #expect(!look.hasDot)
    }

    @Test("a folder with changes has a dot, a clean one has none")
    func folders() {
        let changed = look("/w/src", isDir: true, tone: .conflict)
        #expect(changed.tone == .conflict)
        #expect(changed.hasDot)
        #expect(changed.badgeTitle == "Contains changes")
        #expect(!look("/w/docs", isDir: true).hasDot)
    }

    @Test("a deleted file is struck through, an ignored one has no tone")
    func deletedAndIgnored() {
        let gone = look("/w/gone.ts", deleted: true)
        #expect(gone.isDeleted)
        #expect(gone.tone == .deleted)
        let ignored = look("/w/log.txt", ignored: true, tone: .added)
        #expect(ignored.isIgnored)
        #expect(ignored.tone == nil)
    }

    @Test("marks what is cut, stored in LFS and open in the editor")
    func marks() {
        #expect(look("/w/cut.ts").isCut)
        #expect(look("/w/big.bin").tag == "LFS")
        #expect(look("/w/open.ts").isOpen)
    }
}
