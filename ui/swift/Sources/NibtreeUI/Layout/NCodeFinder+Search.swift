import AppKit
import NibtreeCode

/// How the finder searches: at once when that takes no time, else on another thread, so that no pattern stops the app.
extension NCodeFinder {
    /// The main thread waits so long, or while it draws.
    private static let quickly = Duration.milliseconds(30)
    private static let whileDrawing = Duration.milliseconds(8)
    /// After that a search is given up.
    private static let longest = Duration.seconds(2)
    /// A longer text is counted after a pause, not with each key.
    private static let short = 200_000
    private static let pause = Duration.milliseconds(120)
    /// So many lines around the view are looked at with it.
    private static let around = 50

    /// The text as it is now.
    func now() -> NCodeFindText? {
        if let text {
            return text
        }
        guard let code else {
            return nil
        }
        var units = [UInt16](repeating: 0, count: code.storage.length)
        code.storage.mutableString.getCharacters(&units, range: NSRange(location: 0, length: units.count))
        let text = NCodeFindText(units, starts: code.starts)
        // Without the bar nobody asks again soon.
        self.text = isOpen ? text : nil
        return text
    }

    /// Runs a search. `then` hears nothing when the text or the search is another one by the time it is done.
    func run<Value: Sendable>(
        _ work: Work, isDrawing: Bool = false, isLong: Bool = false,
        _ search: @escaping @Sendable (NCodeFindText, NCodeFindLimit) throws -> Value,
        then: @escaping @MainActor (Result<Value, any Error>) -> Void
    ) {
        works[work]?.cancel()
        works[work] = nil
        guard let text = now() else {
            return
        }
        if !isLong {
            do {
                let limit = NCodeFindLimit(isDrawing ? Self.whileDrawing : Self.quickly)
                then(.success(try search(text, limit)))
                return
            } catch is NCodeFindLimit.Passed {
                // Again, with more time.
            } catch {
                then(.failure(error))
                return
            }
        }
        let (version, longest) = (version, Self.longest)
        works[work] = Task { [weak self] in
            let searching = Task.detached { () -> Result<Value, any Error> in
                do {
                    return .success(try search(text, NCodeFindLimit(longest)))
                } catch {
                    return .failure(error)
                }
            }
            let result = await withTaskCancellationHandler {
                await searching.value
            } onCancel: {
                searching.cancel()
            }
            guard let self, !Task.isCancelled else {
                return
            }
            works[work] = nil
            if version == self.version {
                then(result)
            }
        }
    }

    // MARK: Counting

    /// Counts the matches again. The counter keeps what it says until then.
    func count() {
        pause?.cancel()
        guard let find, isOpen else {
            if query.text.isEmpty {
                show("")
            }
            return
        }
        guard let code, code.storage.length > Self.short else {
            count(find, isLong: false)
            return
        }
        pause = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            if !Task.isCancelled, let self, let find = self.find {
                count(find, isLong: true)
            }
        }
    }

    private func count(_ find: NCodeFind, isLong: Bool) {
        let version = version
        run(.counting, isLong: isLong) { text, limit in
            let all = try find.all(in: text, most: NCodeFindCount.most, limit: limit)
            return Found(ranges: all.matches.map(\.range), isCut: all.isCut, version: version)
        } then: { [weak self] result in
            switch result {
            case .success(let found):
                self?.found = found
                self?.showCount()
            case .failure(let error): self?.fail(error)
            }
        }
    }

    private func fail(_ error: any Error) {
        switch error {
        case is NCodeFindLimit.Passed: show("Too slow", problem: "This search takes too long")
        case let problem as NCodeFindProblem: show("Invalid regex", problem: problem.words)
        default: break
        }
    }

    func showCount() {
        guard isOpen, !isInvalid else {
            return
        }
        if let notice {
            show(notice)
            return
        }
        guard let code, let found, found.version == version, find != nil else {
            return
        }
        let count = NCodeFindCount(found.ranges, isCut: found.isCut, selection: code.carets.main.range)
        show(count.words, problem: count.total == 0 ? count.words : nil)
    }

    // MARK: What is drawn

    /// The matches that touch some units in view, in the order of the text.
    func matches(in range: Range<Int>) -> ArraySlice<Range<Int>> {
        guard isOpen, let find, let code else {
            return []
        }
        if let found, found.version == version,
            !found.isCut || (found.ranges.last?.upperBound ?? 0) >= range.upperBound
        {
            return Self.touching(range, found.ranges)
        }
        if let seen, seen.version == version, seen.part.lowerBound <= range.lowerBound,
            seen.part.upperBound >= range.upperBound
        {
            return Self.touching(range, seen.ranges)
        }
        if let seeing, seeing.version == version, seeing.range.contains(range.lowerBound) {
            return []
        }
        let lines = (first: code.line(at: range.lowerBound), last: code.line(at: range.upperBound))
        let part = code.units(ofLine: max(0, lines.first - Self.around)).lowerBound
            ..< code.units(ofLine: min(code.lineCount - 1, lines.last + Self.around)).upperBound
        see(find, in: part)
        guard let seen, seen.version == version else {
            return []
        }
        return Self.touching(range, seen.ranges)
    }

    private func see(_ find: NCodeFind, in part: Range<Int>) {
        let version = version
        seeing = (version, part)
        isDrawing = true
        run(.seeing, isDrawing: true) { text, limit in
            var ranges: [Range<Int>] = []
            try find.each(in: text, part, limit: limit) { match in
                ranges.append(match.range)
                return true
            }
            return Seen(ranges: ranges, part: part, version: version)
        } then: { [weak self] result in
            // One that failed is not tried again until something changes.
            if case .success(let seen) = result {
                self?.seen = seen
                self?.seeing = nil
                if self?.isDrawing == false {
                    self?.code?.needsDisplay = true
                }
            }
        }
        isDrawing = false
    }

    private static func touching(_ range: Range<Int>, _ all: [Range<Int>]) -> ArraySlice<Range<Int>> {
        var start = all.place(of: range.lowerBound..<range.lowerBound)
        // They do not overlap, so only the one before may reach in.
        if start > 0, all[start - 1].upperBound > range.lowerBound {
            start -= 1
        }
        return all[start...].prefix { $0.lowerBound < range.upperBound }
    }
}
