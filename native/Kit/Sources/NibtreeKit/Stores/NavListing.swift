/// What a list of the Navigation Bar holds (`src/lib/navBar/navListing.svelte.ts`): a folder as it is on the disk now,
/// or the folders of the workspace.
struct NavListing: Equatable, Sendable {
    var items: [NavItem] = []
    var error: String?
    /// Only the first 5000 entries are here.
    var isTruncated = false

    @MainActor
    static func read(_ crumb: FileCrumb, in workspace: WorkspaceStore) async -> NavListing {
        guard let folder = WorkspacePaths.folder(for: crumb.path, in: workspace.folders) else {
            return NavListing(error: "This folder is not in the workspace.")
        }
        do {
            let answer = try await workspace.client.listDirectories(
                rootPath: folder.root, dirPaths: [WorkspacePaths.relative(to: folder.root, crumb.path)],
                repoRoots: workspace.repositories.map(\.root))
            guard let listing = answer.first else {
                return NavListing(error: "Could not read this folder.")
            }
            if let error = listing.error {
                return NavListing(error: error)
            }
            return NavListing(
                items: NavItem.all(in: crumb.path, listing.entries), isTruncated: listing.truncated)
        } catch {
            return NavListing(error: WorkspaceStore.message(error))
        }
    }
}
