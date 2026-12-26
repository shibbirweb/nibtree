import Foundation

@testable import NibtreeKit

/// The real Rust core, one for all tests since it starts once, with a home folder of its own.
enum RealCore {
    static let home: URL = FileManager.default.temporaryDirectory
        .appendingPathComponent("nibtree-kit-tests-\(UUID().uuidString)", isDirectory: true)

    /// The folder of `make-messy-demo.sh`, which CI makes once for all tests.
    static let messyDemo: String? = ProcessInfo.processInfo.environment["NIBTREE_MESSY_DEMO"]

    private static let started: Result<CoreClient, any Error> = Result {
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

    /// A new folder with a difficult name, as the core writes its path.
    static func newFolder(_ client: CoreClient) async throws -> String {
        let folder = home.appendingPathComponent("wörk 日本 🌳 \(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try await client.openWorkspace(folderPath: folder.path).root
    }

    static func newRepository(_ client: CoreClient) async throws -> String {
        let folder = try await newFolder(client)
        let repository: RepoInfo = try await client.call("init_repository", ["folderPath": folder])
        return repository.root
    }

    /// The folder the core keeps the settings in.
    static let settingsFolder = home.appendingPathComponent(AppInfo.settingsFolderName, isDirectory: true)

    /// As on the first start.
    /// The unsaved texts stay: the tests that keep some run at the same time.
    static func removeSettings() throws {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: settingsFolder.path)) ?? []
        for file in files where file != "unsaved" {
            try FileManager.default.removeItem(at: settingsFolder.appendingPathComponent(file))
        }
    }

    static func write(_ text: String, to path: String) throws {
        try Data(text.utf8).write(to: URL(fileURLWithPath: path))
    }
}
