/// A tab's two buttons.
enum NEditorTabPart: Equatable, Sendable {
    case name, close
}

/// Where the keyboard is in a tab strip.
struct NTabStripSpot: Equatable, Sendable {
    let tabId: String
    let part: NEditorTabPart

    /// The next one in the order of the web's buttons: each tab's name, then its close button when the tabs have one.
    /// Without a spot, or when its tab is gone, that is the first one, or the last one backward. Nil past an end, where
    /// the focus leaves the strip.
    static func next(
        after spot: NTabStripSpot?, in tabIds: [String], closes: Bool, backward: Bool
    ) -> NTabStripSpot? {
        let parts: [NEditorTabPart] = closes ? [.name, .close] : [.name]
        let count = tabIds.count * parts.count
        let current = spot.flatMap { spot in
            tabIds.firstIndex(of: spot.tabId).flatMap { index in
                parts.firstIndex(of: spot.part).map { index * parts.count + $0 }
            }
        }
        let next = current.map { backward ? $0 - 1 : $0 + 1 } ?? (backward ? count - 1 : 0)
        guard (0..<count).contains(next) else {
            return nil
        }
        return NTabStripSpot(tabId: tabIds[next / parts.count], part: parts[next % parts.count])
    }
}
