import Foundation

@testable import NibtreeKit

/// The file operations on `entries`, as if they were the disk.
extension StorePlayer {
    private func list(_ name: String, of call: CoreCall) -> [String] {
        let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
        return arguments?[name]?.texts ?? []
    }

    private func isTrue(_ name: String, of call: CoreCall) -> Bool {
        let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
        return arguments?[name] == .bool(true)
    }

    func answerFileOp(_ call: CoreCall) {
        let (sources, target) = (list("sourcePaths", of: call), argument("targetDir", of: call))
        let isTry = isTrue("dryRun", of: call)
        let entryPath = argument("entryPath", of: call)
        let words: [String]
        switch call.command {
        case "file_create": words = [argument("parentDir", of: call), argument("name", of: call)]
        case "file_rename": words = [entryPath, argument("newName", of: call)]
        case "file_trash": words = list("entryPaths", of: call)
        default: words = sources + [">", target]
        }
        fileCalls.append(([isTry ? "try" : String(call.command.dropFirst(5))] + words).joined(separator: " "))
        if let fileFailure {
            core.fail(call, #"{"kind":"invalid","message":"\#(fileFailure)"}"#)
            return
        }
        switch call.command {
        case "file_create":
            let path = WorkspacePaths.join(words[0], words[1])
            put(path, isDir: isTrue("isDir", of: call))
            answer(call, path)
        case "file_rename":
            let path = WorkspacePaths.join(FilePath.parent(of: entryPath), words[1])
            carry(entryPath, to: path)
            answer(call, path)
        case "file_trash":
            words.forEach { take($0) }
            core.answer(call, "null")
        case "file_move" where isTry:
            core.answer(call, clash.map { "\"\($0)\"" } ?? "null")
        case "file_move":
            let moves = sources.map { source in
                WorkspacePaths.Move(from: source, to: WorkspacePaths.join(target, FilePath.split(source).name))
            }
            moves.forEach { carry($0.from, to: $0.to) }
            answer(call, moves)
        default:
            let copies = sources.map { WorkspacePaths.join(target, "copy of \(FilePath.split($0).name)") }
            zip(sources, copies).forEach { put($1, isDir: entries[$0] != nil) }
            answer(call, copies)
        }
    }

    /// Puts an entry into its folder, whose folders are made on the way.
    private func put(_ path: String, isDir: Bool) {
        let (name, folder) = FilePath.split(path)
        if entries[folder] == nil {
            put(folder, isDir: true)
        }
        entries[folder, default: []].append(DirEntry(name: name, isDir: isDir, ignored: false, isRepo: false))
        if isDir {
            entries[path] = []
        }
    }

    private func take(_ path: String) {
        let (name, folder) = FilePath.split(path)
        entries[folder]?.removeAll { $0.name == name }
        entries = entries.filter { !WorkspacePaths.isInside(path, $0.key) }
    }

    private func carry(_ from: String, to: String) {
        let inside = entries.filter { WorkspacePaths.isInside(from, $0.key) }
        take(from)
        put(to, isDir: !inside.isEmpty)
        for (path, list) in inside {
            entries[WorkspacePaths.join(to, WorkspacePaths.relative(to: from, path))] = list
        }
    }
}
