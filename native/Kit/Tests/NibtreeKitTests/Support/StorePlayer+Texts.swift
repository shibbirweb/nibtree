import Foundation

@testable import NibtreeKit

/// A file with a text. Every write gives it another version.
struct DiskText: Equatable {
    var text: String
    var eol = LineEnd.lf
    var isBinary = false
    var version = 1
}

struct KeptText: Equatable {
    let workspaceId: String
    let text: String
    /// The mark of the text it was edited from.
    var base: String?
}

/// Files that are read and written, and texts that are kept unsaved, as if the test were the disk.
extension StorePlayer {
    /// Another app writes a file.
    func write(_ text: String, to path: String) {
        lastVersion += 1
        disk[path] = DiskText(text: text, eol: disk[path]?.eol ?? .lf, version: lastVersion)
    }

    private func arguments(of call: CoreCall) -> JSONValue? {
        // A raw body has them in its first line.
        let line = call.raw.prefix { $0 != UInt8(ascii: "\n") }
        return try? CoreJSON.decode(JSONValue.self, from: call.raw.isEmpty ? call.arguments : Data(line))
    }

    func answerText(_ call: CoreCall) {
        let arguments = arguments(of: call)
        if call.command == "watch_open_files" {
            openFiles.append(arguments?["filePaths"]?.texts ?? [])
            core.answer(call, "null")
            return
        }
        let path = WorkspacePaths.join(argument("repoPath", of: call), argument("filePath", of: call))
        if call.command == "write_worktree_file" {
            if let writeFailure {
                core.fail(call, #"{"kind":"io","message":"\#(writeFailure)"}"#)
                return
            }
            write(argument("content", of: call), to: path)
            answer(call, "\(disk[path]?.version ?? 0)")
            return
        }
        guard let file = disk[path] else {
            core.fail(call, #"{"kind":"io","message":"No such file or directory (os error 2)"}"#)
            return
        }
        let isSame = arguments?["knownVersion"]?.text == "\(file.version)"
        answer(
            call,
            FileContent(
                path: path, content: isSame || file.isBinary ? "" : file.text, eol: file.eol, binary: file.isBinary,
                tooLarge: false, size: file.text.utf8.count, version: "\(file.version)", unchanged: isSame))
    }

    func answerKept(_ call: CoreCall) {
        let arguments = arguments(of: call)
        let tabPath = arguments?["tabPath"]?.text ?? ""
        if keptFailures.contains(call.command) {
            core.fail(call, #"{"kind":"io","message":"Input/output error (os error 5)"}"#)
            return
        }
        switch call.command {
        case "unsaved_list":
            answer(
                call,
                keptTexts.sorted { $0.key < $1.key }.map {
                    UnsavedMeta(
                        tabPath: $0.key, workspaceId: $0.value.workspaceId, savedAt: 1, base: $0.value.base)
                })
        case "unsaved_read":
            guard let kept = keptTexts[tabPath] else {
                core.answer(call, "null")
                return
            }
            answer(
                call,
                UnsavedText(
                    tabPath: tabPath, workspaceId: kept.workspaceId, savedAt: 1, base: kept.base, text: kept.text))
        case "unsaved_remove":
            for path in arguments?["tabPaths"]?.texts ?? [] {
                keptTexts[path] = nil
            }
            core.answer(call, "null")
        default:
            if let keepFailure {
                core.fail(call, #"{"kind":"io","message":"\#(keepFailure)"}"#)
                return
            }
            let text = call.raw.drop { $0 != UInt8(ascii: "\n") }.dropFirst()
            keptTexts[tabPath] = KeptText(
                workspaceId: arguments?["workspaceId"]?.text ?? "", text: String(decoding: text, as: UTF8.self),
                base: arguments?["base"]?.text)
            core.answer(call, "null")
        }
    }
}
