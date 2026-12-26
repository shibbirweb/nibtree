import Foundation
import Testing

@testable import NibtreeKit

@MainActor
@Suite("File icons", .timeLimit(.minutes(1)))
struct FileIconStoreTests {
    private func icon(_ store: FileIconStore, _ fileName: String) -> FileIcon? {
        store.icon(for: fileName, isLight: false)
    }

    @Test("reads a set only while it is chosen, and tells when it is left")
    func sets() async {
        let store = FileIconStore(folder: Samples.iconSets)
        var left = 0
        store.didLeaveSet = { left += 1 }
        #expect(icon(store, "a.rs") == nil)
        #expect(store.unfinished == nil)
        store.use(.minimal)
        #expect(await eventually { store.unfinished == nil })
        #expect(icon(store, "a.rs") == .glyph("code", .orange))
        #expect(left == 0)
        store.use(.minimal)
        #expect(store.unfinished == nil)
        store.use(.material)
        // The other set went before this one is read.
        #expect(icon(store, "a.rs") == nil)
        #expect(left == 1)
        #expect(await eventually { store.unfinished == nil })
        #expect(icon(store, "a.rs") == .picture("rust"))
        store.use(.off)
        #expect(icon(store, "a.rs") == nil)
        #expect(left == 2)
    }

    @Test("a slow read never brings back a set that was left")
    func slowRead() async {
        let store = FileIconStore { set in
            if set == .minimal {
                try await Task.sleep(for: .milliseconds(200))
                return Data(#"{"file":"late gray"}"#.utf8)
            }
            return Data(#"{"file":"new"}"#.utf8)
        }
        store.use(.minimal)
        store.use(.material)
        #expect(await eventually { store.unfinished == nil })
        try? await Task.sleep(for: .milliseconds(400))
        #expect(icon(store, "a") == .picture("new"))
        store.use(.minimal)
        store.use(.off)
        try? await Task.sleep(for: .milliseconds(400))
        #expect(icon(store, "a") == nil)
    }

    @Test("a set that is not there leaves the plain icons")
    func missing() async {
        let store = FileIconStore(folder: URL(fileURLWithPath: "/nowhere é"))
        store.use(.material)
        #expect(await eventually { store.unfinished == nil })
        #expect(icon(store, "a.rs") == nil)
    }
}
