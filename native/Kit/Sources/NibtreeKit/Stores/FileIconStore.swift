import Foundation
import Observation

/// The icon set for files (`src/lib/fileIcons/fileIcons.svelte.ts`), one for the app. A set is read only while it is
/// chosen, off the main thread, and the other one goes first, so two are never in memory together.
@MainActor
@Observable
public final class FileIconStore {
    private struct Loaded {
        let set: FileIconMode
        let map: IconMap
    }

    private var loaded: Loaded?
    @ObservationIgnored public private(set) var mode = FileIconMode.off
    /// Counts the choices, so that a slow read never brings back a set that was left.
    @ObservationIgnored private var choice = 0
    @ObservationIgnored private var reading: Task<Void, Never>?
    @ObservationIgnored private let read: @Sendable (FileIconMode) async throws -> Data

    /// A set was left: the pictures drawn of it can go.
    @ObservationIgnored public var didLeaveSet: () -> Void = {}

    /// `folder` is `static/file-icons`, or its copy in the app.
    public convenience init(folder: URL) {
        self.init { set in
            try Data(contentsOf: folder.appendingPathComponent("\(set.rawValue)/map.json"))
        }
    }

    init(read: @escaping @Sendable (FileIconMode) async throws -> Data) {
        self.read = read
    }

    /// Changes to another set, or to none. A set that cannot be read leaves the plain icons.
    public func use(_ mode: FileIconMode) {
        guard mode != self.mode else {
            return
        }
        self.mode = mode
        choice += 1
        reading = nil
        if loaded != nil {
            loaded = nil
            didLeaveSet()
        }
        guard mode != .off else {
            return
        }
        reading = Task { [weak self, read, choice] in
            let map = await Self.map(of: mode, read)
            guard let self, choice == self.choice else {
                return
            }
            reading = nil
            if let map {
                loaded = Loaded(set: mode, map: map)
            }
        }
    }

    private nonisolated static func map(
        of set: FileIconMode, _ read: @Sendable (FileIconMode) async throws -> Data
    ) async -> IconMap? {
        guard let json = try? await read(set) else {
            return nil
        }
        return IconMap(json: json)
    }

    /// A file's icon by its name; nil while icons are off or on their way.
    public func icon(for fileName: String, isLight: Bool) -> FileIcon? {
        loaded.flatMap { FileIcon(fileName, map: $0.map, of: $0.set, isLight: isLight) }
    }

    /// What it still waits for, in words, or nil.
    public var unfinished: String? {
        reading == nil ? nil : "reading the \(mode.rawValue) file icons"
    }
}
