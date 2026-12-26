import AppKit
import NibtreeKit
import NibtreeScreens

/// `--check`: makes the main window without showing it and answers `ok`, so CI knows that the built app starts and has
/// its files.
/// `--check <folder>` also opens the folder and first prints a line for each repository: how many files changed, a tab
/// and its path in the folder.
@MainActor
enum StartCheck {
    private static var exitCode: Int32?

    /// The program's exit code.
    static func run() -> Int32 {
        _ = NSApplication.shared
        let client = CoreClient()
        let window = MainWindow(named: AppInfo.name, client: client)
        window.layoutIfNeeded()
        if Bundle.main.bundlePath.hasSuffix(".app"), FileIcons.bundled == nil {
            return fail("The app has no file icons")
        }
        guard let content = window.contentView, content.frame.width > 0, content.frame.height > 0 else {
            return fail("The main window has no content")
        }
        if let folderPath = StartArguments.folderPath(
            CommandLine.arguments, workingFolder: FileManager.default.currentDirectoryPath) {
            do {
                try client.start()
            } catch {
                return fail("\(error)")
            }
            Task {
                exitCode = await open(folderPath, in: window)
            }
            // The app does not run, so the main thread's work is done here.
            while exitCode == nil {
                RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
            }
            window.close()
            _ = client.shutdown()
        }
        if let exitCode, exitCode != 0 {
            return exitCode
        }
        print("ok")
        return 0
    }

    private static func open(_ folderPath: String, in window: MainWindow) async -> Int32 {
        let store = window.store
        await store.open(folderPath: folderPath)
        window.layoutIfNeeded()
        if let problem = store.problem {
            return fail("\(problem.title): \(problem.detail)")
        }
        for repo in store.repositories {
            guard let status = store.statuses[repo.root] else {
                return fail("No status of \(repo.root)")
            }
            print("\(status.files.count)\t\(repo.relativePath.isEmpty ? "." : repo.relativePath)")
        }
        return 0
    }

    private static func fail(_ message: String) -> Int32 {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        return 1
    }
}
