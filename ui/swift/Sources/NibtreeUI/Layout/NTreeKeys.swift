import AppKit
import SwiftUI

extension NTree {
    /// Escape ends a drag; then the app sees the key, then the tree. Keys typed in the rename field stay there.
    func pressed(_ press: KeyPress, _ rows: Rows, current: Int?) -> KeyPress.Result {
        if press.key == .escape, dragger.escape() {
            return .handled
        }
        guard renaming == nil else {
            return .ignored
        }
        if onkeydown?(press) == .handled {
            return .handled
        }
        guard let key = NListInput.Key(press.key), let action = NTreeModel.action(for: key, at: current, in: rows)
        else {
            return .ignored
        }
        switch action {
        case .select(let index):
            let id = rows.indices.contains(index) ? rows[index].node.id : selected
            selected = id
            if multiple, let id {
                selection = [id]
            }
        case .expand(let id):
            setOpen(id, true)
        case .collapse(let id):
            setOpen(id, false)
        case .open(let id):
            if let row = rows.first(where: { $0.node.id == id }) {
                onopen?(row.node)
            }
        }
        return .handled
    }
}
