/// Whether files may move or be copied into a folder (`checkDrop` in `src/lib/views/files/dragDrop.ts`). A name that is
/// taken there is the core's to find. The gesture itself is the library's `NTree`.
enum DropCheck: Hashable, Sendable {
    case fine
    /// A move into the folder they are in already.
    case nothingToDo
    case intoItself

    init(_ sourcePaths: [String], into targetDir: String, copies: Bool) {
        if sourcePaths.isEmpty {
            self = .nothingToDo
        } else if sourcePaths.contains(where: { WorkspacePaths.isInside($0, targetDir) }) {
            self = .intoItself
        } else if !copies,
            sourcePaths.allSatisfy({ WorkspacePaths.isSame(FilePath.parent(of: $0), targetDir) })
        {
            self = .nothingToDo
        } else {
            self = .fine
        }
    }
}
