import Foundation

/// The keys of a pick list (`NOptionList`): the arrows, Home and End, and the page keys. The Swift side of ui/web
/// `logic/optionMove.ts`.
enum NOptionMove {
    enum Key: Sendable {
        case down, up, home, end, pageDown, pageUp
    }

    /// The index of the option to pick after `key`, from `current` (-1 when none is picked) among `count` options,
    /// or nil when there are none. Page keys jump by `pageSize`.
    static func next(from current: Int, key: Key, count: Int, pageSize: Int = 8) -> Int? {
        if count <= 0 {
            return nil
        }
        let last = count - 1
        let from = min(last, max(0, current))
        switch key {
        case .down:
            return min(last, current < 0 ? 0 : from + 1)
        case .up:
            return max(0, current < 0 ? last : from - 1)
        case .home:
            return 0
        case .end:
            return last
        case .pageDown:
            return min(last, from + pageSize)
        case .pageUp:
            return max(0, from - pageSize)
        }
    }
}
