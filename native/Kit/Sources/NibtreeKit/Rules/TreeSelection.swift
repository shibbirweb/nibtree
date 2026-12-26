/// The rows selected in the Files panel (`src/lib/views/files/selection.ts`). `order` is always the visible rows, top
/// down.
public struct TreeSelection: Equatable, Sendable {
    public var paths: Set<PathKey> = []
    /// Where a Shift range starts.
    public var anchor: PathKey?
    /// The row the keyboard is on.
    public var focus: PathKey?

    static let none = TreeSelection()

    static func only(_ path: PathKey?) -> TreeSelection {
        guard let path else {
            return .none
        }
        return TreeSelection(paths: [path], anchor: path, focus: path)
    }

    /// Several rows at once, the copies that a paste made for example; the last one has the keyboard.
    static func all(_ paths: [PathKey]) -> TreeSelection {
        TreeSelection(paths: Set(paths), anchor: paths.first, focus: paths.last)
    }

    /// Cmd+click: one row more or less. The next range starts there.
    func toggled(_ path: PathKey) -> TreeSelection {
        TreeSelection(paths: paths.symmetricDifference([path]), anchor: path, focus: path)
    }

    /// Shift+click: the rows from the anchor to this one, instead of what was selected.
    func range(to path: PathKey, in order: [PathKey]) -> TreeSelection {
        guard let target = order.firstIndex(of: path) else {
            return self
        }
        guard let anchor, let start = order.firstIndex(of: anchor) else {
            return .only(path)
        }
        return TreeSelection(paths: Self.rows(order, start, target), anchor: anchor, focus: path)
    }

    /// Shift+Up and Shift+Down: the keyboard moves by `step` rows and selects from the anchor on, and stops at both
    /// ends.
    func extended(by step: Int, in order: [PathKey]) -> TreeSelection {
        guard !order.isEmpty else {
            return self
        }
        guard let focus, let current = order.firstIndex(of: focus) else {
            return .only(step > 0 ? order.first : order.last)
        }
        let next = min(order.count - 1, max(0, current + step))
        let start = anchor.flatMap { order.firstIndex(of: $0) } ?? current
        return TreeSelection(paths: Self.rows(order, start, next), anchor: order[start], focus: order[next])
    }

    private static func rows(_ order: [PathKey], _ first: Int, _ second: Int) -> Set<PathKey> {
        Set(order[min(first, second)...max(first, second)])
    }

    /// The selected rows that are visible, top down.
    func shown(in order: [PathKey]) -> [PathKey] {
        order.filter { paths.contains($0) }
    }

    /// After renames and moves each path is at its new place.
    func following(_ moves: [WorkspacePaths.Move]) -> TreeSelection {
        let index = PathIndex(moves)
        let follow = { (key: PathKey) in index.moved(key.path).map { PathKey($0) } ?? key }
        return TreeSelection(paths: Set(paths.map(follow)), anchor: anchor.map(follow), focus: focus.map(follow))
    }
}

extension TreeSelection {
    /// Without the paths inside another one of them: a folder that moves takes them along.
    static func topLevel(_ paths: [PathKey]) -> [PathKey] {
        let all = Set(paths)
        return paths.filter { !isInside(all, $0) }
    }

    /// What to select once `removed` went to the Trash: the first row left below the last of them, else the nearest one
    /// above.
    static func rowAfterRemoval(of removed: [PathKey], in order: [PathKey]) -> PathKey? {
        let removedSet = Set(removed)
        let isGone = { (path: PathKey) in removedSet.contains(path) || Self.isInside(removedSet, path) }
        guard let last = order.lastIndex(where: isGone) else {
            return nil
        }
        return order[(last + 1)...].first ?? order[..<last].last { !isGone($0) }
    }

    /// Whether one of `folders` holds `path`, which itself does not count. A folder that holds a path ends right before
    /// one of its slashes, with or without that slash, so there is no pass over all the folders.
    private static func isInside(_ folders: Set<PathKey>, _ path: PathKey) -> Bool {
        let text = path.path
        for slash in text.utf8.indices where text.utf8[slash] == UInt8(ascii: "/") {
            if folders.contains(PathKey(String(text[..<slash]))) {
                return true
            }
            let next = text.utf8.index(after: slash)
            if next != text.endIndex, folders.contains(PathKey(String(text[..<next]))) {
                return true
            }
        }
        return false
    }
}
