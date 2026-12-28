/// The buttons of a heading. They take the files as they are when someone presses.
extension ChangesStore {
    public func stageAll(in repoRoot: String) async {
        await stage(files(in: .unstaged, of: repoRoot), in: repoRoot)
    }

    public func unstageAll(in repoRoot: String) async {
        await unstage(files(in: .staged, of: repoRoot), in: repoRoot)
    }

    public func discardAll(in repoRoot: String) async {
        await discard(files(in: .unstaged, of: repoRoot), in: repoRoot)
    }

    private func files(in group: ChangeGroup, of repoRoot: String) -> [FileStatus] {
        workspace?.repositories.first { $0.root == repoRoot }
            .map { RepoSection(repo: $0, status: workspace?.statuses[repoRoot]).files(in: group) } ?? []
    }
}
