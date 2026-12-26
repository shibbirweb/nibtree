import Observation

/// What was cut or copied in the Files panel (`src/lib/views/files/fileClipboard.svelte.ts`): absolute paths, not the
/// files, and not the clipboard of macOS. It outlives the panel being hidden.
@MainActor
@Observable
public final class FileClipboard {
    public enum Mode: Hashable, Sendable {
        case cut, copy
    }

    public private(set) var mode: Mode?
    public private(set) var paths: [String] = []
    /// The rows that are faded: kept, as every row looks itself up in it.
    public private(set) var cutPaths: Set<PathKey> = []

    /// How often something was cut or copied, to tell whether it is still the same.
    @ObservationIgnored private(set) var takes = 0

    init() {}

    func take(_ mode: Mode, _ paths: [String]) {
        takes += 1
        set(mode, paths)
    }

    private func set(_ mode: Mode, _ paths: [String]) {
        self.mode = paths.isEmpty ? nil : mode
        self.paths = paths
        cutPaths = mode == .cut ? Set(paths.map { PathKey($0) }) : []
    }

    func clear() {
        set(.copy, [])
    }

    /// Entries were renamed or moved.
    func follow(_ moves: [WorkspacePaths.Move]) {
        guard let mode else {
            return
        }
        let index = PathIndex(moves)
        set(mode, paths.map { index.moved($0) ?? $0 })
    }

    /// Entries went to the Trash, with all that was in them.
    func forget(_ removed: [String]) {
        guard let mode else {
            return
        }
        let gone = PathIndex(of: removed)
        set(mode, paths.filter { !gone.holds($0) })
    }
}
