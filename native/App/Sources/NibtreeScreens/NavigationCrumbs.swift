import AppKit
import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The Navigation Bar (`src/lib/navBar/NavigationBar.svelte`): the path as crumbs, each with a list of what its folder
/// holds. It is in the toolbar of a file and over the screen without tabs, or floats over a group that has neither.
struct NavigationCrumbs: View {
    let bar: NavigationBar
    let place: NavigationBar.Place
    let target: NavigationBar.Target
    let earlyKeys: EarlyKeys<NSEvent>
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isOpen = bar.isOpen(in: place, for: target)
        let crumbs = isOpen ? bar.crumbs : bar.crumbs(of: target)
        NBreadcrumbs(
            crumbs: crumbs.map { crumb(of: $0) }, label: "Navigation bar", open: isOpen ? bar.openIndex : nil,
            variant: isFloating ? .anchored : .inline
        ) {
            bar.press($0, in: place, for: target)
        }
        .list { crumb in
            NavigationList(bar: bar, turn: bar.turn, anchor: crumb, earlyKeys: earlyKeys).id(bar.turn)
        }
        .nibtreeHelp(isFloating ? "" : target.path?.path ?? "")
        .onDisappear { bar.barGone(place, for: target) }
    }

    private var isFloating: Bool {
        if case .floating = place { true } else { false }
    }

    private func crumb(of crumb: FileCrumb) -> NCrumb {
        if crumb.kind == .file {
            return NCrumb(crumb.name, fileIcon: FileIcons.view(for: crumb.name, in: colorScheme), kind: .file)
        }
        let kind: NCrumb.Kind = crumb.isRepository ? .repo : .folder
        return NCrumb(crumb.name, icon: Self.icon(of: crumb), kind: kind)
    }

    private static func icon(of crumb: FileCrumb) -> GMIconName? {
        if crumb.kind == .workspace {
            return .appWindow
        }
        if crumb.isRepository {
            return .folderGit
        }
        return crumb.kind == .folder ? .folder : nil
    }
}

/// The list of the open crumb.
private struct NavigationList: View {
    let bar: NavigationBar
    let turn: Int
    let anchor: CGRect
    let earlyKeys: EarlyKeys<NSEvent>
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NCrumbPopup(
            entries: bar.entries.map { NCrumbEntry($0, in: colorScheme) }, query: query,
            selected: Binding { bar.selected } set: { bar.selected = $0 }, placeholder: "Type to search",
            message: bar.message, error: bar.hasError, note: bar.note, label: "Navigation bar: \(bar.listedName)",
            anchor: anchor, onpick: { bar.pick($0.id, toSide: PopupKeys.held.contains(.command)) },
            onkeydown: { press($0) }, onclose: { bar.close(returningKeyboard: true) }, onleave: { bar.close() }
        )
        .returningKeyboard { bar.returnsKeyboard }
        .onAppear { bar.listAppeared(turn) }
        .onDisappear { gone() }
    }

    /// The field stays for a moment after a pick: what is typed then goes nowhere.
    private var query: Binding<String> {
        Binding { bar.query } set: { text in
            if bar.isOpen, bar.turn == turn {
                bar.query = text
            }
        }
    }

    /// The popup gives the keyboard back in the turn after it went; what was picked comes after that.
    private func gone() {
        DispatchQueue.main.async { [bar, turn] in
            DispatchQueue.main.async { bar.listWent(turn) }
        }
    }

    /// Right goes into a folder and Left up, also with a text in the field. Escape takes that text first.
    private func press(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let isReturn = PopupKeys.returns.contains(event.keyCode)
        if bar.isLoading, event.keyCode != PopupKeys.escape, isReturn || !held.contains(.command) {
            return earlyKeys.hold(event)
        }
        if isReturn {
            bar.pick(toSide: held.contains(.command))
            return true
        }
        guard held.isEmpty else {
            return false
        }
        switch event.keyCode {
        case PopupKeys.right: bar.goInto()
        case PopupKeys.left: bar.goUp()
        case PopupKeys.escape: bar.escape()
        default: return false
        }
        return true
    }
}

extension NCrumbEntry {
    @MainActor
    init(_ entry: NavEntry, in colorScheme: ColorScheme) {
        let tone: Tone? =
            switch entry.tone {
            case .file(.modified): .modified
            case .file(.added): .added
            case .file(.conflict): .conflict
            case .file(.deleted): .deleted
            case .ignored: .ignored
            case .search: .search
            case nil: nil
            }
        let icon: GMIconName? =
            switch entry.icon {
            case .file: nil
            case .folder: .folder
            case .repository: .folderGit
            case .search: .search
            }
        if let icon {
            self.init(
                id: entry.id, name: entry.name.text, ranges: entry.name.ranges, icon: icon, tone: tone,
                folder: entry.isFolder, title: entry.title)
        } else {
            self.init(
                id: entry.id, name: entry.name.text, ranges: entry.name.ranges,
                fileIcon: FileIcons.view(for: entry.name.text, in: colorScheme), tone: tone, folder: entry.isFolder,
                title: entry.title)
        }
    }
}
