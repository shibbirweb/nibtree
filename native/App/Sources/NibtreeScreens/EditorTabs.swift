import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The strip of a group of tabs (`src/lib/views/EditorTabs.svelte`): one row that scrolls, rows, or the one tab's name
/// in the middle.
struct EditorTabs: View {
    let tabs: TabsStore
    let group: EditorGroup
    /// Its group has the keyboard, or is the only one.
    var isFocused = true
    /// The names of Untitled tabs, by their paths.
    let titles: [String: String]
    let settings: SettingsStore
    let chrome: WindowChrome

    var body: some View {
        let strip = strip
        NTabStrip(
            tabs: strip, active: Binding { group.active } set: { _ in }, label: "Open editors", focused: isFocused,
            layout: layout(of: strip), look: settings.preferences[Preferences.roundedPanels] ? .rounded : .flat,
            onSelect: { tabs.activate($0, in: group.id) }, doubleAction: { tabs.keep($0, in: group.id) },
            onClose: { close($0) }, onUnpin: { tabs.setPinned($0, false) },
            onContextMenu: { tabPath, spot in chrome.openContextMenu(menu(of: tabPath), at: spot) },
            onReorder: { from, to in reorder(from, to) }
        )
        .environment(\.nibtreeKeyboardTurn, chrome.stripTurns[group.id] ?? 0)
    }

    /// The Diff tab, first in the strip and none of the group's. It comes with part 31.
    private var diffTab: [NEditorTabData] { [] }

    /// The names are worked out once for all tabs, as each depends on the others.
    private var strip: [NEditorTabData] {
        diffTab + zip(group.tabs, group.labels).map { NEditorTabData($0, $1, title: titles[$0.path]) }
    }

    private func layout(of strip: [NEditorTabData]) -> NEditorTabLayout {
        let preferences = settings.preferences
        let isTitle = TabStripState.showsTitle(
            isOn: preferences[Preferences.singleTabTitle], tabLimit: preferences[Preferences.tabLimit],
            tabCount: strip.count)
        return isTitle ? .single : preferences[Preferences.wrapTabs] ? .wrap : .scroll
    }

    private func close(_ tabPath: String) {
        Task {
            await tabs.close([tabPath], in: group.id)
        }
    }

    private func reorder(_ from: Int, _ to: Int) {
        let first = diffTab.count
        tabs.move(from: from - first, to: max(0, to - first), in: group.id)
    }

    private func menu(of tabPath: String) -> [NMenuItem] {
        tabs.menu(of: tabPath, in: group.id).map { line -> NMenuItem in
            switch line {
            case .separator:
                return .separator
            case .item(let item):
                return .command(
                    NMenuCommand(label: item.label, disabled: item.isDisabled) {
                        Task { await tabs.perform(item.action, on: tabPath, in: group.id) }
                    })
            }
        }
    }
}

extension NEditorTabData {
    /// The current app shows the plain file icon in a tab, whatever File Icons is set to.
    /// `title` is an Untitled tab's first line.
    init(_ tab: EditorTab, _ label: TabLabel, title: String? = nil) {
        let kind = TabKind(of: tab.path)
        self.init(
            id: tab.path, label: title ?? label.name, icon: Self.icon(of: kind), hint: label.hint,
            title: title.map { "\($0) (not saved to a file yet)" } ?? tab.tooltip,
            preview: tab.isPreview, dirty: tab.isDirty, pinned: tab.isPinned, mono: kind.isCommit)
    }

    private static func icon(of kind: TabKind) -> GMIconName {
        switch kind {
        case .file, .untitled: .file
        case .terminal: .terminal
        case .commit: .commit
        case .git(.compare), .branch, .compare: .gitCompare
        case .git(.reflog): .undo
        case .git(.fileHistory), .git(.lineHistory), .git(.shelf): .history
        }
    }
}
