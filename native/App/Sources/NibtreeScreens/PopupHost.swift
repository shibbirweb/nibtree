import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI

/// Shows the popup of a window that searches, if one is open (the end of `src/lib/views/Workspace.svelte`).
struct PopupHost: View {
    let popups: WindowPopups
    let files: FilesStore
    let tabs: TabsStore
    let settings: SettingsStore
    /// Runs a command in the window.
    let run: @MainActor (CommandId) -> Void

    var body: some View {
        if let popup = popups.current {
            view(popup)
                .id(popups.turn)
                .onAppear { popups.isDrawn = true }
                .onDisappear { [turn = popups.turn] in gone(turn) }
        }
    }

    @ViewBuilder
    private func view(_ popup: WindowPopups.Popup) -> some View {
        switch popup {
        case .quickOpen(let model): QuickOpenPopup(model: model, popups: popups, settings: settings, run: run)
        case .searchEverywhere(let model): SearchPopup(model: model, popups: popups, settings: settings)
        case .recentFiles(let model):
            RecentPopup(model: model, popups: popups, files: files, tabs: tabs, settings: settings)
        }
    }

    /// The palette gives the keyboard back in the turn after it went; what was picked comes after that.
    private func gone(_ turn: Int) {
        DispatchQueue.main.async { [popups] in
            DispatchQueue.main.async {
                // Another one may show by now.
                if popups.current == nil || popups.turn == turn {
                    popups.isDrawn = false
                }
            }
        }
    }
}

extension WindowPopups {
    /// Whether a palette shows. It closes by Escape, a press outside or `NCommandPaletteControl.dismiss`.
    var isOpen: Binding<Bool> {
        Binding { [weak self] in
            self?.current != nil
        } set: { [weak self] isOpen in
            if !isOpen {
                self?.close()
            }
        }
    }
}

/// Quick Open: files, commands, a line, symbols and help (`src/lib/quickOpen/QuickOpen.svelte`).
private struct QuickOpenPopup: View {
    let model: QuickOpen
    let popups: WindowPopups
    let settings: SettingsStore
    let run: @MainActor (CommandId) -> Void
    @State private var control = NCommandPaletteControl()

    var body: some View {
        NCommandPalette(
            open: popups.isOpen, items: model.list.entries.map { NPaletteItem($0) },
            query: Binding { model.typed } set: { model.typed = $0 },
            placeholder: "Search files by name, or type ? for help", status: model.status,
            statusTone: model.hasError ? .warning : .faint, emptyText: model.list.emptyText,
            fieldIcon: model.mode == .commands ? .carets : .search, label: "Quick Open",
            onpick: { pick($0) }, onkeydown: { press($0) }
        )
        .control(control)
    }

    private func pick(_ item: NPaletteItem) {
        // Read now: the keys may be up later.
        let toSide = PopupKeys.held.contains(.command)
        guard let pick = model.pick(item.id) else {
            return
        }
        control.dismiss()
        switch pick {
        case .file(let path, let place): popups.open(path, at: place, toSide: toSide)
        case .command(let command): popups.run(command, with: run)
        case .place(let place): popups.go(to: place)
        }
    }

    /// The keys that opened it change to files or commands, or go down when they show already. Tab stays.
    private func press(_ event: NSEvent) -> Bool {
        let press = PressedKey(event)
        let modes: [(CommandId, QuickOpenMode)] = [(.editGoToFile, .files), (.viewCommandPalette, .commands)]
        for (command, mode) in modes where command.isPressed(press, settings.customKeys) {
            if model.mode == mode {
                control.step(by: 1)
            } else {
                model.typed = mode.prefix
            }
            return true
        }
        return event.keyCode == PopupKeys.tab
    }
}

extension CommandId {
    /// Whether these are its keys now.
    func isPressed(_ press: PressedKey, _ custom: CustomKeys) -> Bool {
        let keys = CommandRegistry.commands.first { $0.id == self }?.keys(custom)
        return keys.flatMap { Keybinding(keys: $0) }.map { press.matches($0) } ?? false
    }
}

/// The numbers of the keys that a popup hears itself, and the ones held.
enum PopupKeys {
    /// With the key or click under way. By the time it is looked at, the keyboard may be another.
    @MainActor
    static var held: NSEvent.ModifierFlags {
        NSApplication.shared.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
    }

    static let returns: Set<UInt16> = [36, 76]
    static let tab: UInt16 = 48
    static let left: UInt16 = 123
    static let right: UInt16 = 124
    static let escape: UInt16 = 53
    static let backspace: UInt16 = 51
    static let delete: UInt16 = 117
}

extension NSymbolBadge.Tone {
    init(_ tone: SymbolBadgeLook.Tone) {
        switch tone {
        case .type: self = .type
        case .interface: self = .interface
        case .function: self = .function
        case .constant: self = .constant
        }
    }
}

extension NPaletteItem.Badge {
    init(_ look: SymbolBadgeLook) {
        self.init(letter: look.letter, tone: NSymbolBadge.Tone(look.tone), title: look.label)
    }
}

extension NPaletteItem {
    init(_ entry: QuickOpenList.Entry) {
        switch entry.row {
        case .file(let file):
            self.init(
                id: entry.id, title: file.name.text, ranges: file.name.ranges, icon: .file, folder: file.folder.text,
                folderRanges: file.folder.ranges, tooltip: file.path, section: entry.section)
        case .command(let command):
            self.init(
                id: entry.id, title: command.title.text, ranges: command.title.ranges,
                category: command.category.text, categoryRanges: command.category.ranges, keys: command.keys,
                section: entry.section, checked: command.isChecked, disabled: !command.isEnabled,
                reason: command.reason)
        case .line(let label, _):
            self.init(id: entry.id, title: label, icon: .arrowRight, section: entry.section)
        case .symbol(let symbol):
            self.init(
                id: entry.id, title: symbol.name.text, ranges: symbol.name.ranges, badge: Badge(symbol.badge),
                container: symbol.container?.text, folder: symbol.location, tooltip: symbol.title)
        case .outline(let symbol):
            self.init(
                id: entry.id, title: symbol.name.text, ranges: symbol.name.ranges, badge: Badge(symbol.badge),
                depth: symbol.depth, container: symbol.container, folder: ":\(symbol.place.line)")
        case .help(let mode):
            self.init(id: entry.id, title: mode.label, prefix: mode.prefix, section: entry.section)
        }
    }
}
