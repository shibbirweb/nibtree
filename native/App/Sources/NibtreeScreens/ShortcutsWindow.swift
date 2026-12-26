import NibtreeKit
import NibtreeUI
import SwiftUI

/// Help > Keyboard Shortcuts: every shortcut, those of the menu bar first (`src/lib/help/ShortcutsDialog.svelte`).
struct ShortcutsWindow: View {
    let chrome: WindowChrome
    private let openLink: @MainActor (HelpLink) -> Void
    private let sections: [ShortcutHelpSection]
    @State private var query = ""

    init(custom: CustomKeys, chrome: WindowChrome, openLink: @escaping @MainActor (HelpLink) -> Void) {
        self.chrome = chrome
        self.openLink = openLink
        sections = ShortcutHelp.sections(ShortcutSettings.usable(custom))
    }

    var body: some View {
        let shown = ShortcutHelp.filtered(sections, by: query)
        NDialog(open: isOpen, title: "Keyboard Shortcuts", variant: .panel, width: .xlarge) {
            NStack(gap: .lg) {
                if shown.isEmpty {
                    NEmptyState(title: "No shortcut matches the filter.", variant: .panel, titleTone: .dim)
                }
                ForEach(shown, id: \.title) { section in
                    ShortcutsSection(section: section)
                }
            }
        } toolbar: {
            NToolbar(variant: .dialog, label: "Filter") {
                NStack(grow: true) {
                    NSearchField(
                        value: $query, placeholder: "Filter by action or key, for example: terminal, commit, F7",
                        label: "Filter shortcuts", autofocus: !chrome.isStill, width: .fill)
                }
                NText(count(shown), tone: .dim, size: .small, tabular: true)
            }
        } footnote: {
            NText(
                "The Edit, Code and View items with keys work where the menu shows them enabled.", tone: .dim,
                size: .small)
        } actions: {
            // It opens the settings, which come with part 53.
            NButton("Change Shortcuts", size: .small, disabled: true) {}
            NButton("Open Online Version", size: .small) { openLink(.shortcuts) }
        }
    }

    private var isOpen: Binding<Bool> {
        Binding {
            chrome.isShortcutsOpen
        } set: { isOpen in
            chrome.isShortcutsOpen = isOpen
        }
    }

    private func count(_ shown: [ShortcutHelpSection]) -> String {
        let total = Self.rows(sections)
        let isFiltered = query.contains { !$0.isWhitespace }
        return isFiltered ? "\(Self.rows(shown)) of \(total)" : "\(total) shortcuts"
    }

    private static func rows(_ sections: [ShortcutHelpSection]) -> Int {
        sections.reduce(0) { $0 + $1.rows.count }
    }
}

private struct ShortcutsSection: View {
    let section: ShortcutHelpSection

    var body: some View {
        NStack(gap: .none) {
            NSectionTitle(title: section.title, variant: .caps, heading: .three)
            ForEach(section.rows, id: \.self) { row in
                NRow(size: .entry, line: true) {
                    NStack(gap: .none, grow: true) {
                        NText(row.label)
                        if !row.context.isEmpty {
                            NText(row.context, tone: .dim, size: .small)
                        }
                    }
                    keys(row.keys)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(section.title)
    }

    private func keys(_ keys: [String]) -> some View {
        NStack(direction: .row, gap: .sm, align: .center) {
            ForEach(Array(keys.enumerated()), id: \.offset) { index, text in
                if index > 0 {
                    NText("or", tone: .dim, size: .xsmall)
                }
                NKbd(keys: text)
            }
        }
    }
}
