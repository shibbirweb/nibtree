/// What a watcher event, or a write by the app, needs read again: the rules of `src/lib/stores/refreshPlan.ts`. The
/// watcher (src-tauri/src/watcher.rs) says which kind of change happened, and each kind reads only what it can change.
public enum RefreshPlan {
    public struct Repository: Equatable, Sendable {
        /// Read the status again (with its hash, so an unchanged one costs no update).
        public let status: Bool
        /// Read the branches again (the active repository only).
        public let refs: Bool
    }

    public struct Workspace: Equatable, Sendable {
        /// The Files panel lists its open folders again.
        public let listing: Bool
        /// Tabs of files outside every repository read their file again.
        public let looseFiles: Bool
        /// Look for repositories that appeared or disappeared.
        public let rescan: Bool
    }

    public struct WriteFallback: Equatable, Sendable {
        /// Repositories whose status was not read since the write.
        public let statusOf: [String]
        /// No watcher event at all since the write (ignored paths, or no watcher): the files views read again.
        public let files: Bool
    }

    /// How long a write by the app waits for the watcher's event before it reads by itself.
    public static let watcherFallback = Duration.milliseconds(1500)

    /// Every repository event can change the status; only refs and config changes reach the branches.
    public static func repository(_ event: RepoChangedEvent) -> Repository {
        Repository(status: true, refs: event.refs || event.config)
    }

    /// HEAD, the index, entries or a `.gitattributes` changed: what Git LFS lists may have changed with them. An edit
    /// of a file's content alone never changes it.
    public static func treeChanged(_ event: RepoChangedEvent) -> Bool {
        event.refs || event.index || event.structure || event.attributes
    }

    public static func workspace(_ event: WorkspaceChangedEvent) -> Workspace {
        Workspace(
            listing: event.structure || event.reposChanged,
            looseFiles: event.outsideRepos || event.structure || event.reposChanged,
            rescan: event.reposChanged)
    }

    /// The app wrote files at `writtenAt`, and the watcher's event normally refreshes everything once. Asked
    /// `watcherFallback` later, this says what is still to do.
    public static func writeFallback(
        writtenAt: Int, repoRoots: [String], statusReadAt: (String) -> Int, watcherEventAt: Int
    ) -> WriteFallback {
        WriteFallback(
            statusOf: repoRoots.filter { statusReadAt($0) < writtenAt }, files: watcherEventAt < writtenAt)
    }
}
