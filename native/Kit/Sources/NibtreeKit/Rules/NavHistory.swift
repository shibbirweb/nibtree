/// The places of a window that Back and Forward go through (`NavigationHistory` in `src/lib/stores/navHistory.ts`). A
/// small move says better where the place is; another file or a move far away is a new one.
@MainActor
final class NavHistory {
    enum Direction: Sendable {
        case back, forward
    }

    /// How it went to show a place: it shows, someone went elsewhere, or it is not there any more.
    enum Outcome: Sendable {
        case shown, cancelled, gone
    }

    private struct Places {
        var back: [NavPlace] = []
        var forward: [NavPlace] = []
        var current: NavPlace?
    }

    static let mostPlaces = 50

    private var places = Places()
    /// Changes when everything is forgotten: a step that was under way then has nothing to go on with.
    private var life = 0

    var back: [NavPlace] { places.back }
    var forward: [NavPlace] { places.forward }
    var current: NavPlace? { places.current }

    /// Notes where someone is; true for a new place.
    @discardableResult
    func record(_ place: NavPlace) -> Bool {
        // A commit's tab, a terminal and a text without a file are no places.
        if case .file(let file) = place, !TabKind.isFile(file.path.path) {
            return false
        }
        if let current, current.isSameSpot(as: place) {
            places.current = current.refined(by: place)
            return false
        }
        if let current {
            places.back.append(current)
            if places.back.count > Self.mostPlaces {
                places.back.removeFirst()
            }
        }
        places.forward = []
        places.current = place
        return true
    }

    /// The file that someone is in has them at another line now, and nobody moved there: the text changed under the
    /// caret, or a place was past its end. It is never a new place.
    /// False when they are in no such file.
    @discardableResult
    func carry(to file: NavPlace.File) -> Bool {
        guard places.current?.isIn(file.path) == true else {
            return false
        }
        places.current = .file(file)
        return true
    }

    func goBack() -> NavPlace? {
        guard let target = places.back.popLast() else {
            return nil
        }
        if let current {
            places.forward.append(current)
        }
        places.current = target
        return target
    }

    func goForward() -> NavPlace? {
        guard let target = places.forward.popLast() else {
            return nil
        }
        if let current {
            places.back.append(current)
        }
        places.current = target
        return target
    }

    /// One step with `show`. It moves first, so that what the opening file tells refines the new place. A place that is
    /// gone goes, with all others in its file, and the next one is tried; after a cancelled step everything is as it
    /// was. Returns the place that shows.
    func travel(_ direction: Direction, show: @MainActor (NavPlace) async -> Outcome) async -> NavPlace? {
        while true {
            let before = places
            guard let target = direction == .back ? goBack() : goForward() else {
                return nil
            }
            let life = self.life
            let outcome = await show(target)
            guard life == self.life else {
                return nil
            }
            if outcome == .shown {
                return target
            }
            places = before
            guard outcome == .gone else {
                return nil
            }
            _ = direction == .back ? places.back.popLast() : places.forward.popLast()
            if case .file(let file) = target {
                forget(file.path)
            }
        }
    }

    /// A file is not there any more.
    func forget(_ filePath: PathKey) {
        places.back.removeAll { $0.isIn(filePath) }
        places.forward.removeAll { $0.isIn(filePath) }
        if places.current?.isIn(filePath) == true {
            places.current = nil
        }
    }

    /// Files were renamed or moved: `moved` gives the new path of one that was.
    func follow(_ moved: @escaping (String) -> String?) {
        let follow = { (place: NavPlace) -> NavPlace in
            if case .file(let file) = place, let path = moved(file.path.path) {
                return .file(NavPlace.File(path, line: file.line))
            }
            return place
        }
        places = Places(
            back: places.back.map(follow), forward: places.forward.map(follow), current: places.current.map(follow))
    }

    func clear() {
        life += 1
        places = Places()
    }
}
