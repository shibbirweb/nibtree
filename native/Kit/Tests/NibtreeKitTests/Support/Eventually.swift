import Foundation

/// Waits until `condition` holds, and says whether it did in time.
@MainActor
func eventually(within limit: Duration = .seconds(30), _ condition: () -> Bool) async -> Bool {
    let end = ContinuousClock.now + limit
    while !condition() {
        if ContinuousClock.now > end {
            return false
        }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return true
}

/// Runs git and gives what it printed.
@discardableResult
func runGit(_ arguments: [String]) throws -> Data {
    let git = Process()
    git.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    git.arguments = ["git"] + arguments
    let output = Pipe()
    git.standardOutput = output
    try git.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    git.waitUntilExit()
    return data
}

/// What `git status` counts as changed: every file, without the repositories inside this one.
func gitChangeCount(_ repoPath: String) throws -> Int {
    let data = try runGit([
        "--no-optional-locks", "-C", repoPath, "status", "--porcelain", "-z", "--untracked-files=all",
    ])
    var fields = String(decoding: data, as: UTF8.self).split(separator: "\0")[...]
    var count = 0
    while let entry = fields.popFirst() {
        // A rename's old path is a field of its own.
        if entry.hasPrefix("R") {
            fields = fields.dropFirst()
        }
        if !(entry.hasPrefix("??") && entry.hasSuffix("/")) {
            count += 1
        }
    }
    return count
}
