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
    @State private var replaceField = NInputControl()

    var body: some View {
        NCommandPalette(
            open: popups.isOpen, query: Binding { model.query } set: { model.query = $0 },
            placeholder: model.placeholder, status: model.status, statusTone: model.hasError ? .warning : .faint,
            size: .wide, label: "Search Everywhere", field: field, onkeydown: { press($0) },
            scopes: { scopes }, fieldStart: { replaceArrow }, fieldEnd: { toggles }, results: { results },
            replace: { replaceRow }
        )
        .selectingQuery()
        .control(control)
        .onChange(of: model.queryTurn) { control.focusField() }
        .onChange(of: model.replaceTurn) { replaceField.focus() }
    }

    // MARK: Find in Files and Replace in Files

    @ViewBuilder
    private var replaceArrow: some View {
        if model.tab == .text {
            let label = model.isReplaceOpen ? "Hide Replace Field" : "Show Replace Field"
            NIconButton(
                icon: model.isReplaceOpen ? .chevronDown : .chevronRight, label: label, iconSize: .normal, size: .small,
                title: model.isReplaceOpen
                    ? label : CommandId.editReplaceInFiles.words(after: label, settings.customKeys)
            ) {
                model.toggleReplace()
            }
        }
    }

    @ViewBuilder
    private var toggles: some View {
        if model.tab == .text {
            NSearchToggles(
                options: Binding {
                    NSearchOptions(
                        matchCase: model.options.matchCase, wholeWords: model.options.wholeWords,
                        regex: model.options.regex)
                } set: {
                    model.setOptions(
                        TextSearchOptions(matchCase: $0.matchCase, wholeWords: $0.wholeWords, regex: $0.regex))
                }, titles: EditorFindBar.toggleTitles)
        }
    }

    @ViewBuilder
    private var replaceRow: some View {
        if model.tab == .text, model.isReplaceOpen {
            NStack(grow: true) {
                NInput(
                    value: Binding { model.replacement } set: { model.replacement = $0 }, width: .fill,
                    placeholder: "Replace with", label: "Replace with"
                )
                .control(replaceField)
            }
            NButton(
                model.isReplacing ? "Stop" : "Replace All", variant: model.isReplacing ? .default : .danger,
                size: .small, disabled: !model.isReplacing && !model.canReplace
            ) {
                model.replace(in: .everyFile)
            }
            .nibtreeHelp(
                model.isReplacing ? "Stop replacing" : "Replace every match in every file (asks first)")
        }
    }

    /// The keys of the toggles by their places on the keyboard: with Option they type other letters.
    private static let optionKeys: [UInt16: WritableKeyPath<TextSearchOptions, Bool>] = [
        8: \.matchCase, 13: \.wholeWords, 7: \.regex,
    ]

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
            SearchPopupLine(row: row, isSelected: state.selected, model: model)
        } empty: {
            NEmptyState(title: model.emptyText, variant: .panel, titleTone: .dim)
        }
    }

    /// Return or a click; with Shift or Command the file opens in the preview tab.
    private func activate(_ row: SearchPopupRow) {
        let isPreview = !PopupKeys.held.isDisjoint(with: [.shift, .command])
        guard let pick = model.pick(row) else {
            return
        }
        control.dismiss()
        popups.open(pick.path, at: pick.place, isPreview: isPreview)
    }

    /// Tab, the keys of the tabs and those of the toggles, also in the Replace field. The list has the arrows and
    /// Return of the search field.
    private func press(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if model.tab == .text, held.contains(.option), held.isDisjoint(with: [.command, .control]),
            let option = Self.optionKeys[event.keyCode] {
            var options = model.options
            options[keyPath: option].toggle()
            model.setOptions(options)
            return true
        }
        if event.keyCode == PopupKeys.escape {
            control.dismiss()
            return true
        }
        if event.keyCode == PopupKeys.tab {
            model.step(held.contains(.shift) ? -1 : 1)
            return true
        }
        guard !held.isDisjoint(with: [.command, .control, .option]) else {
            return false
        }
        let press = PressedKey(event)
        if CommandId.editReplaceInFiles.isPressed(press, settings.customKeys) {
            model.openReplace()
            return true
        }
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
