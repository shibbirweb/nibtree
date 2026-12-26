import Testing

@testable import NibtreeKit

/// The cases of `saveQueue.test.ts`.
@MainActor
@Suite("Save queue")
struct SaveQueueTests {
    @Test("goes on at once when nothing is saved")
    func idle() async {
        #expect(await SaveQueue.whenIdle { false })
    }

    @Test("waits for the save that runs")
    func waits() async {
        var checks = 0
        let isIdle = await SaveQueue.whenIdle(step: .milliseconds(1)) {
            checks += 1
            return checks < 3
        }
        #expect(isIdle)
        #expect(checks == 3)
    }

    @Test("gives up on a save that never ends")
    func givesUp() async {
        #expect(await !SaveQueue.whenIdle(step: .milliseconds(1), limit: .milliseconds(5)) { true })
    }
}
