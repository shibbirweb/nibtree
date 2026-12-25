/// What the left of the status bar is about.
public enum ShownRepository: Hashable, Sendable {
    case repository(RepoInfo)
    /// A file outside every repository.
    case outside
    case nothing
}

extension WorkspaceStore {
    /// The repository tied to what is on the screen. Without tabs, that is the selected change's.
    public func screenRepository(_ changes: ChangesStore) -> ScreenRepository {
        guard changes.selection != nil else {
            return .active
        }
        let selected = changes.list(of: self).selected
        return RepoPicks.screenRepository(of: .change(repoRoot: selected?.repoRoot), in: repositories)
    }

    /// With Auto the repository on the screen, else the active one (`contextRepo` in `StatusBar.svelte`).
    public func shownRepository(_ changes: ChangesStore, isAuto: Bool) -> ShownRepository {
        if isAuto {
            switch screenRepository(changes) {
            case .repository(let repoRoot):
                if let repository = repositories.first(where: { $0.root == repoRoot }) {
                    return .repository(repository)
                }
            case .outside:
                return .outside
            case .active:
                break
            }
        }
        return activeRepository.map { .repository($0) } ?? .nothing
    }
}

/// Says when the active repository should follow the screen: only when the screen moves to another one, so that one
/// picked elsewhere stays active until then.
public struct ScreenFollower: Sendable {
    private var last = ScreenRepository.active

    public init() {}

    /// The repository to make active, if any.
    public mutating func moved(to screen: ScreenRepository) -> String? {
        defer { last = screen }
        if screen != last, case .repository(let repoRoot) = screen {
            return repoRoot
        }
        return nil
    }
}
