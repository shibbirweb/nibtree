import NibtreeKit
import NibtreeUI
import SwiftUI

/// A line of Search Everywhere's results (`SearchResults.svelte`, `SymbolResult.svelte` and `TextResult.svelte` in
/// `src/lib/search`).
struct SearchPopupLine: View {
    let row: SearchPopupRow
    let isSelected: Bool
    let model: SearchEverywhere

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
        case .symbol(let symbol, _): line(of: symbol)
        case .more(_, let label):
            NRow(selected: isSelected) {
                NIcon(.more, size: .normal)
                NText(label)
            }
        case .textFile(let file): heading(of: file)
        case .textLine(let line):
            NRow(selected: isSelected) {
                NStack(align: .end, width: .xxsmall) {
                    NText("\(line.line)", tone: .faint, size: .compact, mono: true)
                }
                NStack(grow: true) {
                    NHighlightText(text: line.text.text, ranges: line.text.ranges, variant: .mark).line(mono: true)
                }
            }
        }
    }

    private func line(of symbol: SymbolRow) -> some View {
        NRow(selected: isSelected) {
            NSymbolBadge(letter: symbol.badge.letter, tone: NSymbolBadge.Tone(symbol.badge.tone))
                .accessibilityLabel(symbol.badge.label)
            NHighlightText(text: symbol.name.text, ranges: symbol.name.ranges).line()
            if let container = symbol.inContainer {
                NHighlightText(text: container.text, ranges: container.ranges).line(tone: .dim, size: .small)
            }
            NSpacer()
            NText(symbol.location, tone: .faint, size: .small, truncate: true)
        }
        .nibtreeHelp(symbol.title)
    }

    private func heading(of file: TextFileRow) -> some View {
        NRow {
            NIcon(.file, size: .medium)
            NText(file.name, weight: .semibold, truncate: true)
            NStack(grow: true) {
                NText(file.folder, tone: .faint, size: .small, truncate: true)
            }
            NText("\(file.count)", tone: .faint, size: .xsmall)
            if model.isReplaceOpen {
                NButton("Replace", size: .mini, disabled: model.isReplacing || !model.canReplace) {
                    model.replace(in: .files([file.path]))
                }
                .nibtreeHelp("Replace the matches in this file (asks first)")
            }
        }
        .nibtreeHelp(file.path)
    }
}
