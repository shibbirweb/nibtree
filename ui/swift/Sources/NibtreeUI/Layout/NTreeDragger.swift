import AppKit
import Observation
import SwiftUI

/// A drag over a tree: what it carries and where a drop would go (nil for nowhere).
struct NTreeDrag: Equatable, Sendable {
    var ids: [String]
    var mode: NTreeDropMode
    var target: NTreeDropPlace?
    /// Comes from outside the tree: the system draws its own image, so there is no ghost.
    let outside: Bool
}

/// The pointer of a drag in the tree. Only the ghost reads it, so a move does not draw the tree again.
@MainActor
@Observable
final class NTreePointer {
    var spot = CGPoint.zero
}

/// What a drag asks its tree, set anew by each of the tree's bodies.
@MainActor
struct NTreeDragHost {
    let rowCount: Int
    /// The id of the row at an index.
    let rowId: (Int) -> String?
    /// Whether a drag may start from the row.
    let canDrag: (Int) -> Bool
    /// The ids a drag from this row carries: the selection when the row is in it.
    let idsFor: (String) -> [String]
    let isFolder: (String) -> Bool
    /// A folder that is closed now, to open while hovered.
    let isClosedFolder: (String) -> Bool
    let parents: () -> [String: String]
    let open: (String) -> Void
    let drop: ([String], NTreeDropPlace, NTreeDropMode) -> Void
    /// The drag changed: the tree draws its target.
    let show: (NTreeDrag?) -> Void
}

/// The pointer drag of a tree: the target follows the pointer (`NTreeDrop` decides where a drop may land), a closed
/// folder under it opens after a moment, the list scrolls near its edges, Option copies and Escape cancels. A drag from
/// outside the tree (files from the Finder) gets the same target, hover and scrolling. The Swift side of ui/web
/// `logic/treeDragger.svelte.ts`; every spot is in the tree's own space.
@MainActor
final class NTreeDragger {
    let placed = NTreePlaced()
    let list = NVirtualListControl()
    let pointer = NTreePointer()
    var host: NTreeDragHost? {
        didSet { knownParents = nil }
    }
    private(set) var drag: NTreeDrag? {
        didSet {
            if drag != oldValue {
                host?.show(drag)
            }
        }
    }
    /// The press under way does not drag (it cannot, or Escape canceled it): ignored until it ends.
    private var ignoresPress = false
    private var spot = CGPoint.zero
    private var hovered: String?
    private var opening: Task<Void, Never>?
    private var frames: Task<Void, Never>?
    private var knownParents: [String: String]?

    /// Each node's parent, worked out once per body of the tree, and only for a drag.
    var parents: [String: String] {
        if let knownParents {
            return knownParents
        }
        let parents = host?.parents() ?? [:]
        knownParents = parents
        return parents
    }

    /// The index of the row under a spot, if any.
    func row(at spot: CGPoint) -> Int? {
        guard let host, placed.list.contains(spot) else {
            return nil
        }
        let scrolled = list.seen?.minY ?? 0
        return NRowSpans.even(count: host.rowCount, height: NRowHeight.normal.points)
            .index(at: spot.y - placed.list.minY + scrolled)
    }

    /// The pointer moved with the button down, from a press at `start`. Shift, Cmd and Ctrl presses select instead.
    func moved(from start: CGPoint, to spot: CGPoint, modifiers: NSEvent.ModifierFlags) {
        guard !ignoresPress, let host else {
            return
        }
        if drag == nil {
            guard modifiers.isDisjoint(with: [.shift, .command, .control]), let index = row(at: start),
                host.canDrag(index), let rowId = host.rowId(index)
            else {
                ignoresPress = true
                return
            }
            drag = NTreeDrag(ids: host.idsFor(rowId), mode: .move, target: nil, outside: false)
            startFrames()
        }
        follow(spot, mode: modifiers.contains(.option) ? .copy : .move)
    }

    /// The button came up: the rows land, if they can.
    func released() {
        ignoresPress = false
        guard let finished = drag, !finished.outside else {
            return
        }
        cancel()
        if let target = finished.target {
            host?.drop(finished.ids, target, finished.mode)
        }
    }

    /// Escape: ends a drag of the tree's own rows; returns whether there was one.
    func escape() -> Bool {
        guard let drag, !drag.outside else {
            return false
        }
        cancel()
        ignoresPress = true
        return true
    }

    func cancel() {
        drag = nil
        hover(nil)
        frames?.cancel()
        frames = nil
    }

    /// A drag from outside the tree is at `spot`, carrying `ids` (such as file paths); it always copies.
    func outside(at spot: CGPoint, ids: [String]) {
        if let drag, !drag.outside {
            return
        }
        if drag == nil {
            drag = NTreeDrag(ids: ids, mode: .copy, target: nil, outside: true)
            startFrames()
        } else {
            drag?.ids = ids
        }
        follow(spot, mode: .copy)
    }

    /// The drag from outside ends here: where it lands, nil for nowhere.
    func endOutside() -> NTreeDropPlace? {
        guard let finished = drag, finished.outside else {
            return nil
        }
        cancel()
        return finished.target
    }

    private func follow(_ spot: CGPoint, mode: NTreeDropMode) {
        guard var next = drag, let host else {
            return
        }
        self.spot = spot
        if !next.outside {
            pointer.spot = spot
        }
        let inside = CGRect(origin: .zero, size: placed.size).contains(spot)
        let rowId = row(at: spot).flatMap { host.rowId($0) }
        next.mode = mode
        next.target = NTreeDrop.place(
            for: NTreeDropHit(rowId: rowId, inside: inside), dragging: next.ids, mode: mode, parents: parents,
            isFolder: host.isFolder)
        drag = next
        hover(rowId.flatMap { host.isClosedFolder($0) ? $0 : nil })
    }

    /// A closed folder under the pointer opens after a moment.
    private func hover(_ folder: String?) {
        guard folder != hovered else {
            return
        }
        hovered = folder
        opening?.cancel()
        opening = nil
        guard let folder else {
            return
        }
        opening = Task { @MainActor [weak self] in
            try? await Task.sleep(for: NTreeDrop.hoverOpen)
            guard !Task.isCancelled, let self, self.hovered == folder, let host = self.host else {
                return
            }
            if host.isClosedFolder(folder) {
                host.open(folder)
            }
        }
    }

    private func startFrames() {
        frames?.cancel()
        frames = Task { @MainActor [weak self] in
            while !Task.isCancelled, self?.frame() == true {
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    /// Every frame of a drag: scrolls near the list's edges, hears Option come and go while the pointer rests, and
    /// keeps the target current. Returns whether the drag goes on.
    private func frame() -> Bool {
        guard let drag else {
            return false
        }
        let copies = drag.outside || NSEvent.modifierFlags.contains(.option)
        let mode = copies ? NTreeDropMode.copy : .move
        var changed = mode != drag.mode
        if let seen = list.seen, spot.x >= placed.list.minX, spot.x <= placed.list.maxX {
            let step = NDragScroll.step(pointer: spot.y, top: placed.list.minY, bottom: placed.list.maxY)
            if step != 0 {
                list.scroll(to: seen.minY + step)
                changed = true
            }
        }
        if changed {
            follow(spot, mode: mode)
        }
        return true
    }
}
