import Observation

/// The groups of the split editor, as the Window menu, the tab menu and the lines between them change them.
extension TabsStore {
    /// Settings > Editor > Split editor.
    var splits: Bool { settings.preferences[Preferences.splitEditor] }

    /// The keyboard went into a group, or someone clicked in it.
    public func focus(_ groupId: Int) {
        guard groupId != groups.focused.id, groups[groupId] != nil else {
            return
        }
        var next = groups
        next.focus(groupId)
        put(next)
        saveSoon()
    }

    /// Split Right and Split Down: the group splits, and the tab opens in the new one too, which gets the keyboard. The
    /// old group keeps the tab it shows.
    public func split(_ tabPath: String?, _ direction: GroupLayout.Direction, from groupId: Int? = nil) {
        var next = groups
        if let groupId {
            next.focus(groupId)
        }
        guard splits, next.canSplit(tabPath) else {
            return
        }
        next.split(tabPath, direction)
        apply(next)
        editors.focus(groups.focused.id)
    }

    /// Move Tab to Next Group; the keyboard goes with it.
    public func moveToOtherGroup(_ tabPath: String, from groupId: Int) {
        guard splits else {
            return
        }
        var next = groups
        next.move(tabPath, from: groupId)
        if next != groups {
            apply(next)
            editors.focus(groups.focused.id)
        }
    }

    /// Focus First Group is 0, Focus Second Group 1. With one group the second one is made by a split to the right.
    public func focusGroup(at index: Int) {
        guard splits else {
            return
        }
        if index > 0, groups.groups.count < 2 {
            split(shown, .right)
        } else if groups.groups.indices.contains(index) {
            let groupId = groups.groups[index].id
            focus(groupId)
            editors.focus(groupId)
        }
    }

    /// Focus Next Group is 1, Focus Previous Group -1, going round.
    public func stepGroup(_ step: Int) {
        let count = groups.groups.count
        focusGroup(at: (groups.focusedIndex + step + count) % count)
    }

    /// A line between groups is dragged; at its end the layout is saved.
    public func setRatio(_ ratio: Double, at path: String, isDone: Bool) {
        var next = groups
        next.setRatio(ratio, at: path)
        if next != groups {
            put(next)
        }
        if isDone {
            saveSoon()
        }
    }

    /// Open to the Side: all of them in the same group, the next one, or a new one on the right.
    func openToSide(_ filePaths: [String]) {
        var target: Int?
        for path in filePaths {
            open(path, in: target ?? groups.target(of: path, toSide: splits), pin: true, isLimited: true)
            target = groups.focused.id
        }
    }

    /// Without the setting there is one group, which takes the tabs of all others in. No text goes by that.
    func followSplitSetting() {
        let isOn = withObservationTracking {
            splits
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followSplitSetting()
            }
        }
        if !isOn {
            edit { $0.merge() }
        }
    }
}
