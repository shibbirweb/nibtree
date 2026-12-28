/// The keyboard on its way from the text of one tab to that of another. Until the new one is on the screen the old one
/// still has it, and must not get what is typed.
struct ComingText {
    fileprivate var tab: PathKey?
    fileprivate var groupId = 0
    fileprivate var claim: WindowKeyboard.Claim?
    fileprivate var turn = 0
}

extension FilesInEditor {
    /// The tab on the screen gets the keyboard, which another text had. A file that opens at a line has whoever opened
    /// it wait for it.
    func expectText() {
        let shown = tabs.shown.map { PathKey($0) }
        coming.tab = host.isArriving(shown) ? nil : shown
        coming.groupId = tabs.groups.focused.id
        coming.claim = keyboard.claim()
        coming.turn += 1
    }

    /// The number of the change of tabs whose text is still on its way to the keyboard; nil when none is.
    public var comingText: Int? {
        guard let tab = coming.tab, let claim = coming.claim, tabs.shown.map({ PathKey($0) }) == tab,
            tabs.groups.focused.id == coming.groupId, shownInstead(of: tab.path) == nil,
            editor(of: tab.path)?.panes[coming.groupId]?.hasKeyboard != true, keyboard.allows(claim)
        else {
            return nil
        }
        return coming.turn
    }

    /// The text of the tab that shows has the keyboard.
    public var hasKeyboardInShown: Bool { editor(of: tabs.shown)?.hasKeyboard == true }
}
