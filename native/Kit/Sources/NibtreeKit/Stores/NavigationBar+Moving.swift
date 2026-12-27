/// The keys and clicks of an open list.
extension NavigationBar {
    private var selectedItem: NavItem? { rows.indices.contains(selected) ? rows[selected].item : nil }

    /// Right: into the folder that is selected. A file stays closed.
    public func goInto() {
        if !isLoading, let item = selectedItem, item.kind != .file {
            enter(item)
        }
    }

    private func enter(_ item: NavItem) {
        crumbs = crumbs.entering(item, at: openIndex)
        open(at: crumbs.count - 1)
    }

    /// Left: to the folder above, with the one it came from selected.
    public func goUp() {
        let previous = crumbs.previousIndex(of: openIndex)
        if isOpen, previous != openIndex {
            open(at: previous)
        }
    }

    /// Return or a click, on the entry that is selected. `toSide` opens a file in the other group.
    public func pick(toSide: Bool = false) {
        guard !isLoading else {
            return
        }
        if let item = selectedItem {
            if item.kind == .file {
                openFile(item.path, toSide: toSide)
            } else {
                enter(item)
            }
        } else if entries.first?.id == NavEntry.searchId {
            searchEverywhere()
        }
    }

    public func pick(_ entryId: String, toSide: Bool) {
        if !isLoading, let index = entries.firstIndex(where: { WorkspacePaths.isSame($0.id, entryId) }) {
            selected = index
            pick(toSide: toSide)
        }
    }

    private func openFile(_ filePath: String, toSide: Bool) {
        close()
        Task {
            await leave()
            texts.open(filePath, toSide: toSide)
        }
    }

    /// The keyboard is where it was before, when Search Everywhere asks who had it.
    private func searchEverywhere() {
        let text = SettingValues.trimmed(query)
        close(returningKeyboard: true)
        isLeadingToSearch = true
        Task {
            await leave()
            search(text)
            isLeadingToSearch = false
        }
    }
}
