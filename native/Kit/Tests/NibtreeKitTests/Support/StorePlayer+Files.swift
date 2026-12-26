import Foundation

@testable import NibtreeKit

/// The folders a `list_directories` asked for, inside `root`, and the stamps it sent.
struct ListCall: Equatable {
    let root: String
    let dirPaths: [String]
    let known: [String: String]
}

extension StorePlayer {
    /// Lists the folders of `entries` as the core does, with their names as the stamp.
    func answerListing(_ call: CoreCall) {
        let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
        let asked = ListCall(
            root: argument("rootPath", of: call), dirPaths: arguments?["dirPaths"]?.texts ?? [],
            known: (arguments?["known"]?.fields ?? [:]).compactMapValues(\.text))
        listed.append(asked)
        guard entries[asked.root] != nil else {
            core.fail(call, #"{"kind":"invalid","message":"Folder does not exist"}"#)
            return
        }
        answer(call, asked.dirPaths.map { listing($0, of: asked) })
    }

    private func listing(_ dirPath: String, of asked: ListCall) -> FolderListing {
        guard let found = entries[WorkspacePaths.join(asked.root, dirPath)] else {
            return FolderListing(
                dirPath: dirPath, stamp: "", unchanged: false, entries: [], truncated: false, error: "No such file")
        }
        let stamp = found.map { "\($0.name)\($0.ignored ? "!" : "")" }.joined(separator: "/")
        let isUnchanged = asked.known[dirPath] == stamp
        return FolderListing(
            dirPath: dirPath, stamp: stamp, unchanged: isUnchanged, entries: isUnchanged ? [] : found,
            truncated: found.count > 5000, error: nil)
    }

    /// Whether files are among the entries of their folders, as the core says it: no for one outside the workspace, and
    /// for all past the most it looks at.
    func answerExisting(_ call: CoreCall) {
        guard !cannotLook else {
            core.fail(call, #"{"kind":"io","message":"No answer"}"#)
            return
        }
        let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
        let roots = arguments?["workspaceRoots"]?.texts ?? []
        let paths = arguments?["filePaths"]?.texts ?? []
        answer(
            call,
            paths.enumerated().map { index, path in
                let (name, folder) = FilePath.split(path)
                return index < 64 && roots.contains { WorkspacePaths.isInside($0, path) }
                    && (entries[folder]?.contains { !$0.isDir && WorkspacePaths.isSame($0.name, name) } ?? false)
            })
    }

    /// Entries were created or deleted in a workspace folder.
    func entriesChanged(_ folderRoot: String) throws {
        let event = WorkspaceChangedEvent(
            workspaceRoot: folderRoot, reposChanged: false, structure: true, outsideRepos: false)
        try send(event, name: WorkspaceChangedEvent.name)
    }
}

extension Samples {
    /// Entries by their names; one that ends in "/" is a folder.
    static func entries(_ names: String...) -> [DirEntry] {
        names.map { name in
            let isDir = name.hasSuffix("/")
            return DirEntry(name: isDir ? String(name.dropLast()) : name, isDir: isDir, ignored: false, isRepo: false)
        }
    }

    static func keys(_ paths: [String]) -> [PathKey] { paths.map { PathKey($0) } }

    /// `static/file-icons` of the repository.
    static let iconSets = (0..<6).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        .appendingPathComponent("static/file-icons", isDirectory: true)
}

/// Numbers that are the same on every run.
struct SeededNumbers {
    private var state: Int

    init(_ seed: Int) {
        state = seed
    }

    mutating func next(below limit: Int) -> Int {
        state = (state * 1_103_515_245 + 12345) % 2_147_483_648
        return state % limit
    }
}
