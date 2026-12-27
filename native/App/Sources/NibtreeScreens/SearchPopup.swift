import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI

/// Search Everywhere (`src/lib/search/FileSearch.svelte`): its tabs over the field, and a list that the field drives.
struct SearchPopup: View {
    let model: SearchEverywhere
    let popups: WindowPopups
    let settings: SettingsStore
    @State private var control = NCommandPaletteControl()
    @State private var field = NListField()

    var body: some View {
        NCommandPalette(
            open: popups.isOpen, query: Binding { model.query } set: { model.query = $0 },
            placeholder: model.placeholder, status: model.status, statusTone: model.hasError ? .warning : .faint,
            size: .wide, label: "Search Everywhere", field: field, onkeydown: { press($0) },
            scopes: { scopes }, results: { results }
        )
        .selectingQuery()
        .control(control)
    }

    @ViewBuilder
    private var scopes: some View {
        NTabs(
            tabs: SearchTab.shown.map { NTab(value: $0, label: $0.label, title: title(of: $0)) },
            value: Binding { model.tab } set: { model.switchTo($0) }, label: "Search in", variant: .underline,
            keepFocus: true)
        if let capped = model.capped {
            NTag("Capped", size: .small)
                .nibtreeHelp(capped)
        }
    }

    private func title(of tab: SearchTab) -> String {
        tab.command?.words(after: tab.label, settings.customKeys) ?? "\(tab.label) (Double Shift)"
    }

    private var results: some View {
        NList(
            items: model.rows, itemKey: \.id, label: "Results",
            selected: Binding { model.selected } set: { model.selected = $0 }, skip: { !$0.isSelectable },
            height: .xlarge, virtual: .relaxed, field: field, fieldKeys: .drive, clickActivates: true,
            onActivate: { activate($0) }
        ) { row, state in
            SearchPopupLine(row: row, isSelected: state.selected)
        } empty: {
            NEmptyState(title: model.emptyText, variant: .panel, titleTone: .dim)
        }
    }

    /// Return or a click; with Shift or Command the file opens in the preview tab.
    private func activate(_ row: SearchPopupRow) {
        let isPreview = !NSEvent.modifierFlags.isDisjoint(with: [.shift, .command])
        guard let pick = model.pick(row) else {
            return
        }
        control.dismiss()
        popups.open(pick.path, at: pick.place, isPreview: isPreview)
    }

    /// Tab and the keys of the tabs. The list has the arrows and Return.
    private func press(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if event.keyCode == KeyNumber.tab {
            model.step(held.contains(.shift) ? -1 : 1)
            return true
        }
        guard !held.isDisjoint(with: [.command, .control, .option]) else {
            return false
        }
        let press = PressedKey(event)
        let tab = CommandRegistry.commands.lazy
            .compactMap { command in SearchTab(for: command.id).map { (command.id, $0) } }
            .first { $0.0.isPressed(press, settings.customKeys) }?.1
        guard let tab else {
            return false
        }
        model.switchTo(tab)
        return true
    }
}

/// A line of the results (`src/lib/search/SearchResults.svelte`).
private struct SearchPopupLine: View {
    let row: SearchPopupRow
    let isSelected: Bool

    var body: some View {
        switch row {
        case .header(let label): NSectionTitle(title: label, variant: .picker)
        case .file(let file, _):
            NRow(selected: isSelected) {
                NIcon(.file, size: .normal)
                NHighlightText(text: file.name.text, ranges: file.name.ranges).line()
                NHighlightText(text: file.folder.text, ranges: file.folder.ranges)
                    .line(tone: .faint, size: .small, givesWay: true)
            }
            .nibtreeHelp(file.path)
        case .more(_, let label):
            NRow(selected: isSelected) {
                NIcon(.more, size: .normal)
                NText(label)
            }
        }
    }
}
