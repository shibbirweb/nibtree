import Foundation

@testable import NibtreeKit

/// A store over a core that answers by itself, but keeps the `get_status` calls for the test while `holds` is set, and
/// those of the commands in `holdsAlso`.
@MainActor
final class StorePlayer {
    let core: FakeCore
    let store: WorkspaceStore
    var holds: Bool
    var holdsAlso: Set<String> = []
    var held: [CoreCall] = []
    var commands: [String] = []
    /// The repositories of a folder by its path; none is a folder that is gone.
    var folders: [String: [RepoInfo]] = [:]
    var notes: [WorkspaceNote] = []
    /// The answer to `read_workspace_file`; none is an error.
    var workspaceFile: WorkspaceFile?
    /// What each `write_workspace_file` wrote: the file, then its folders.
    var written: [[String]] = []
    var canWrite = true
    /// What each folder holds, by its absolute path; none is a folder that is gone.
    var entries: [String: [DirEntry]] = [:]
    /// What each `list_directories` asked for.
    var listed: [ListCall] = []
    /// What each file operation was asked for, in words.
    var fileCalls: [String] = []
    /// What the next file operations fail with; nil runs them on `entries`.
    var fileFailure: String?
    /// The name that a move finds taken.
    var clash: String?
    /// Whether `files_exist` fails.
    var cannotLook = false
    /// What `get_status` fails with; nil answers it.
    var statusFailure: String?
    /// The files with a text, by their absolute paths.
    var disk: [String: DiskText] = [:]
    /// The version of the file that was written last.
    var lastVersion = 1
    /// The texts kept unsaved, by their tab's path: whose workspace it is, and the text.
    var keptTexts: [String: KeptText] = [:]
    /// What each `watch_open_files` said.
    var openFiles: [[String]] = []
    /// What the next writes of a file or of a kept text fail with.
    var writeFailure: String?
    var keepFailure: String?
    /// The `unsaved_` commands that fail.
    var keptFailures: Set<String> = []
    /// The index of files, which finds the ones of `entries`.
    var search = SearchPlay()
    private var playing: Task<Void, Never>?

    init(holds: Bool = true) throws {
        self.holds = holds
        let (client, core) = try FakeCore.client()
        self.core = core
        store = WorkspaceStore(client: client, windowLabel: "test", scanDelay: .milliseconds(100))
        store.onNote = { [weak self] in self?.notes.append($0) }
        playing = Task { [weak self] in
            while let call = await core.nextCall() {
                self?.play(call)
            }
        }
    }

    func stop() {
        store.close()
        playing?.cancel()
    }

    private func play(_ call: CoreCall) {
        commands.append(call.command)
        if holdsAlso.contains(call.command) {
            held.append(call)
        } else {
            answer(call)
        }
    }

    /// Answers a call as the core would.
    func answer(_ call: CoreCall) {
        switch call.command {
        case "open_workspace":
            let folderPath = argument("folderPath", of: call)
            guard let repos = folders[folderPath] else {
                core.fail(call, #"{"kind":"invalid","message":"Folder does not exist: \#(folderPath)"}"#)
                return
            }
            answer(call, WorkspaceInfo(root: folderPath, name: FilePath.split(folderPath).name, repos: repos))
        case "discover_repositories":
            answer(call, folders[argument("workspaceRoot", of: call)] ?? [])
        case "read_workspace_file":
            if let workspaceFile {
                answer(call, workspaceFile)
            } else {
                core.fail(call, #"{"kind":"io","message":"No such file"}"#)
            }
        case "write_workspace_file":
            let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
            written.append([arguments?["filePath"]?.text ?? ""] + (arguments?["folders"]?.texts ?? []))
            if canWrite {
                core.answer(call, "null")
            } else {
                core.fail(call, #"{"kind":"io","message":"Disk full"}"#)
            }
        case "files_exist":
            answerExisting(call)
        case "list_directories":
            answerListing(call)
        case let command where command.hasPrefix("file_search_"):
            answerSearch(call)
        case let command where command.hasPrefix("symbol_search_") || command == "document_symbols":
            answerSymbols(call)
        case let command where command.hasPrefix("text_search") || command.hasPrefix("replace_in_files"):
            answerTextSearch(call)
        case let command where command.hasPrefix("file_"):
            answerFileOp(call)
        case "read_worktree_file", "write_worktree_file", "watch_open_files":
            answerText(call)
        case let command where command.hasPrefix("unsaved_"):
            answerKept(call)
        case "init_repository":
            let folderPath = argument("folderPath", of: call)
            folders[folderPath] = [Samples.repo(folderPath)]
            answer(call, Samples.repo(folderPath))
        case "get_refs":
            answer(call, Refs(local: [], remote: [], tags: [], remotes: [argument("repoPath", of: call)]))
        case "get_status" where holds:
            held.append(call)
        case "get_status" where statusFailure != nil:
            let reason = statusFailure ?? ""
            core.fail(call, #"{"kind":"command","message":"\#(reason)"}"#)
        case "get_status":
            answerStatus(call, files: 0)
        default:
            core.answer(call, "null")
        }
    }

    func argument(_ name: String, of call: CoreCall) -> String {
        let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
        guard case .string(let value)? = arguments?[name] else {
            return ""
        }
        return value
    }

    func answer(_ call: CoreCall, _ reply: some Encodable) {
        core.answer(call, (try? Samples.json(reply)) ?? "")
    }

    /// A status with this many files; its hash is that number.
    func answerStatus(_ call: CoreCall, files: Int) {
        let status = Samples.status((0..<files).map { Samples.file("\($0)") })
        answer(call, StatusSnapshot(hash: "\(files)", status: status))
    }

    func send(_ event: some Encodable, name: String) throws {
        core.send(CoreEvent(name: name, json: Data(try Samples.json(event).utf8)), to: .window("test"))
    }

    func workspaceChanged(_ folderRoot: String) throws {
        let event = WorkspaceChangedEvent(
            workspaceRoot: folderRoot, reposChanged: true, structure: true, outsideRepos: false)
        try send(event, name: WorkspaceChangedEvent.name)
    }

    func repoChanged(_ repo: RepoInfo) throws {
        let event = RepoChangedEvent(
            repoPath: repo.root, refs: false, config: false, index: false, opState: false, workTree: true,
            structure: false, attributes: false)
        try send(event, name: RepoChangedEvent.name)
    }
}
