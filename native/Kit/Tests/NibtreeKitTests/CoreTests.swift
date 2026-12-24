import Testing

@testable import NibtreeKit

@Suite("Core")
struct CoreTests {
    @Test("the Rust core is linked in and lets a normal start go on")
    func prepares() {
        let exitCode = Core.prepare()
        #expect(exitCode == nil)
    }
}
