import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI
import UniformTypeIdentifiers

/// The files that a drag from Finder carries. They are read from the drag's own pasteboard, as SwiftUI gives them only
/// after the drop.
@MainActor
final class FinderDrag {
    private(set) var paths: [String] = []

    func read() {
        let found = NSPasteboard(name: .drag).readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
        paths = (found as? [URL] ?? []).map { $0.path }
    }
}

/// Files from Finder over the Files panel (`src/lib/views/files/explorerFinder.ts`): the tree shows where they would
/// land, opens folders and scrolls as for its own rows. They are copied; the originals stay.
struct FinderDrop: DropDelegate {
    let tree: NTreeControl
    let files: FilesStore
    let drag: FinderDrag

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.fileURL]) && MainActor.assumeIsolated { !files.isAsking }
    }

    func dropEntered(info: DropInfo) {
        let spot = info.location
        MainActor.assumeIsolated {
            drag.read()
            tree.dragFromOutside(at: spot, ids: drag.paths)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let spot = info.location
        MainActor.assumeIsolated { tree.dragFromOutside(at: spot, ids: drag.paths) }
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) {
        MainActor.assumeIsolated { tree.cancelOutsideDrag() }
    }

    func performDrop(info: DropInfo) -> Bool {
        let spot = info.location
        return MainActor.assumeIsolated { land(at: spot) }
    }

    @MainActor
    private func land(at spot: CGPoint) -> Bool {
        drag.read()
        let paths = drag.paths
        // The last spot counts.
        tree.dragFromOutside(at: spot, ids: paths)
        guard let place = tree.endOutsideDrag(), !paths.isEmpty else {
            return false
        }
        let folder: String? =
            switch place {
            case .top: nil
            case .folder(let path): path
            }
        Task { [files] in
            await files.receive(paths, in: folder)
        }
        return true
    }
}

extension FileKey {
    /// Nil for a key that no file operation has.
    init?(_ press: KeyPress) {
        let name: Name
        switch press.key {
        // AppKit's characters for F2 and F6.
        case KeyEquivalent("\u{F705}"): name = .f2
        case KeyEquivalent("\u{F709}"): name = .f6
        case .deleteForward: name = .delete
        // What the key types, and what SwiftUI calls it.
        case KeyEquivalent("\u{7F}"), .delete: name = .backspace
        case .escape: name = .escape
        default:
            guard press.modifiers.contains(.command) else {
                return nil
            }
            name = .letter(String(press.key.character))
        }
        self.init(
            name, command: press.modifiers.contains(.command), control: press.modifiers.contains(.control),
            option: press.modifiers.contains(.option), shift: press.modifiers.contains(.shift))
    }
}
