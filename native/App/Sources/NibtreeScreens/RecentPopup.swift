import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI

/// Recent Files (`src/lib/recentFiles/RecentFiles.svelte`): the files that were shown last, with the one before the
/// file on the screen highlighted.
struct RecentPopup: View {
    let model: RecentFilesPopup
    let popups: WindowPopups
    let files: FilesStore
    let tabs: TabsStore
    let settings: SettingsStore
    @State private var control = NCommandPaletteControl()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let rows = model.rows
        NCommandPalette(
            open: popups.isOpen, items: items(rows), query: Binding { model.query } set: { model.query = $0 },
            placeholder: "Type to filter", emptyText: model.emptyText, fieldSize: .compact, label: model.title,
            preferred: model.start(rows)?.path, onpick: { pick($0) }, onkeydown: { press($0) },
            rowEnd: { item in removeButton(item) }, head: { head }, footer: { footer }
        )
        .control(control)
    }

    private func items(_ rows: [SearchRow]) -> [NPaletteItem] {
        let changes = files.changes
        let dirty = Set(tabs.all.filter(\.isDirty).map { PathKey($0.path) })
        return rows.map { file in
            NPaletteItem(
                id: file.path, title: file.name.text, ranges: file.name.ranges, icon: .file,
                fileIcon: FileIcons.view(for: file.name.text, in: colorScheme), folder: file.folder.text,
                folderRanges: file.folder.ranges, tooltip: file.path,
                tone: changes.tone(of: file.path).map { NPaletteItem.Tone($0) },
                dirty: dirty.contains(PathKey(file.path)))
        }
    }

    private var head: some View {
        NStack(direction: .row, gap: .md, align: .center) {
            NStack(grow: true) {
                NText(model.title, weight: .semibold, truncate: true)
            }
            NToggleButton(
                pressed: Binding { model.editedOnly } set: { model.editedOnly = $0 }, label: "Edited only",
                text: "Edited only", icon: model.editedOnly ? .check : nil, variant: .filter,
                title: "Show only the files edited in the app")
            if let keys = ownKeys {
                NKbd(keys: KeyText.symbols(keys))
            }
        }
    }

    /// The keys that opened it; pressed again they change to the edited files.
    private var ownKeys: String? {
        CommandRegistry.commands.first { $0.id == .editRecentFiles }?.keys(settings.customKeys)
    }

    private func removeButton(_ item: NPaletteItem) -> some View {
        NIconButton(
            icon: .x, label: "Remove \(item.title) from Recent Files", iconSize: .compact, size: .micro,
            title: "Remove from Recent Files"
        ) {
            model.remove(item.id)
        }
    }

    @ViewBuilder
    private var footer: some View {
        hint(KeyText.words("Enter"), "open")
        hint(KeyText.words("CmdOrCtrl+Enter"), "open to the side")
        hint(KeyText.symbols("Cmd+Backspace"), "remove")
    }

    private func hint(_ keys: String, _ words: String) -> some View {
        NStack(direction: .row, gap: .xs, align: .center) {
            NKbd(keys: keys)
            NText(words, tone: .dim, size: .small)
        }
    }

    private func pick(_ item: NPaletteItem) {
        let toSide = PopupKeys.held.contains(.command)
        control.dismiss()
        popups.openRecent(item.id, toSide: toSide)
    }

    private func press(_ event: NSEvent) -> Bool {
        if CommandId.editRecentFiles.isPressed(PressedKey(event), settings.customKeys) {
            model.editedOnly.toggle()
            return true
        }
        if removesRow(event), let item = control.highlighted() {
            model.remove(item.id)
            return true
        }
        return event.keyCode == PopupKeys.tab
    }

    /// Delete, only when it has no letter to take in the field. A keyboard without that key has Cmd+Backspace.
    private func removesRow(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags
        if event.keyCode == PopupKeys.delete {
            return held.isDisjoint(with: [.option, .shift]) && control.isCaretAtEnd
        }
        return event.keyCode == PopupKeys.backspace && held.contains(.command) && model.query.isEmpty
    }
}

extension NPaletteItem.Tone {
    init(_ tone: FileTone) {
        switch tone {
        case .deleted: self = .deleted
        case .added: self = .added
        case .modified: self = .modified
        case .conflict: self = .conflict
        }
    }
}
