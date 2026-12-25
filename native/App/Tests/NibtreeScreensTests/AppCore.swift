import Foundation
import NibtreeKit

/// The real core for the window tests, one for all of them since it starts once, with a home folder of its own.
enum AppCore {
    private static let environment = ProcessInfo.processInfo.environment
    /// The folder of `make-messy-demo.sh`, which CI makes.
    static let messyDemo: String? = environment["NIBTREE_MESSY_DEMO"]
    /// Where the pictures of the window go; without it they are drawn and dropped.
    static let pictures: String? = environment["NIBTREE_PICTURES"]

    private static let started: Result<CoreClient, any Error> = Result {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("nibtree-app-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        // Before the core reads them: neither the settings nor the git config of whoever runs the tests.
        setenv("HOME", home.path, 1)
        setenv("GIT_CONFIG_NOSYSTEM", "1", 1)
        let client = CoreClient()
        try client.start()
        return client
    }

    static func client() throws -> CoreClient {
        try started.get()
    }
}

/// A core that never answers, for windows with nothing open.
struct SilentCore: CoreTransport {
    func start(_ receiver: any CoreReceiver) -> Bool { true }
    func call(_ call: CoreCall) {}
    func releaseWindow(_ windowLabel: String) {}
    func shutdown() -> Int32 { 0 }
}
