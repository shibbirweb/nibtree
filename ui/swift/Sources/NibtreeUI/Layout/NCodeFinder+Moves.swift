import AppKit
import NibtreeCode

/// Going to matches, selecting them and putting something in their place.
extension NCodeFinder {
    // MARK: Going there

    /// Return, Cmd+G and F3. Also without the bar, with the last search; without one the bar opens.
    public func next() {
        go(isForward: true)
    }

    public func previous() {
        go(isForward: false)
    }

    private func go(isForward: Bool) {
        guard let code else {
            return
        }
        guard let find = findNow() else {
            open(replaces: false)
            return
        }
        let selection = code.carets.main.range
        run(.moving) { text, limit in
            try isForward
                ? find.first(from: selection.upperBound, in: text, not: selection, limit: limit)
                : find.last(before: selection.lowerBound, in: text, not: selection, limit: limit)
        } then: { [weak self] result in
            if let self, let found = answer(result), let match = found {
                select(match.range)
            }
        }
    }

    /// The search as it is. Without the bar the language may be another one by now.
    private func findNow() -> NCodeFind? {
        if !isOpen {
            makeFind()
        }
        return find
    }

    /// Typing in the bar goes to the first match from where the caret was.
    func jump() {
        guard let find else {
            return
        }
        let anchor = anchor
        run(.moving) { text, limit in
            try find.first(from: min(anchor, text.units.count), in: text, limit: limit)
        } then: { [weak self] result in
            guard let self, let match = try? result.get() else {
                return
            }
            isJumping = true
            select(match.range)
            isJumping = false
        }
    }

    private func select(_ match: Range<Int>) {
        guard let code else {
            return
        }
        code.openFolds(over: match)
        code.select(NCodeCarets(NCodeCaret(match)))
        view?.showMatch(match)
    }

    // MARK: Selecting all

    /// Select All Occurrences: each match of the bar, or without the bar each place with the text of the selection or
    /// with the word at the caret.
    public func selectAll() {
        guard let code else {
            return
        }
        guard isOpen, let find else {
            selectOccurrences(most: NCodeFindCount.mostSelected) { [weak self] in
                self?.tellTooMany("occurrences")
            }
            return
        }
        run(.moving) { text, limit in
            let all = try find.all(in: text, most: NCodeFindCount.mostSelected, limit: limit)
            return Found(ranges: all.matches.map(\.range), isCut: all.isCut, version: 0)
        } then: { [weak self] result in
            guard let self, let all = answer(result), !all.ranges.isEmpty else {
                return
            }
            guard !all.isCut else {
                tellTooMany("matches")
                return
            }
            code.select(NCodeCarets(all.ranges.map { NCodeCaret($0) }))
            view?.takeKeyboard()
        }
    }

    /// Shift+Cmd+L: each place with the text of the selection. More than 1001 are none, without a word.
    /// False without one selection.
    public func selectSame() -> Bool {
        guard let code, code.others.isEmpty, !code.selection.isEmpty else {
            return false
        }
        selectOccurrences(most: NCodeFindCount.mostSelected + 1) {}
        return true
    }

    /// What a search gave. One that took too long says so in the counter, as counting does.
    private func answer<Value>(_ result: Result<Value, any Error>) -> Value? {
        switch result {
        case .success(let value): return value
        case .failure(let error):
            if isOpen {
                fail(error)
            }
            return nil
        }
    }

    private func selectOccurrences(most: Int, _ tooMany: @escaping @MainActor () -> Void) {
        guard let code else {
            return
        }
        let (selection, words) = (code.carets.main.range, NCodeWords(code.language))
        run(.moving) { text, limit in
            try NCodeOccurrences(of: selection, in: text, words: words, most: most, limit: limit)
        } then: { result in
            guard let found = try? result.get() else {
                return
            }
            switch found {
            case .none: break
            case .tooMany: tooMany()
            case .found(let ranges, let main):
                code.select(NCodeCarets(ranges.map { NCodeCaret($0) }, main: main))
            }
        }
    }

    private func tellTooMany(_ things: String) {
        onnotice?(
            "Too many \(things) to select",
            "Select All Occurrences works up to \(NCodeFindCount.mostSelected.formatted()) matches.")
    }

    // MARK: Replacing

    /// The selected match gives way and the next one is selected. When none is selected it only goes to the next.
    public func replace() {
        guard let code, code.isEditable, isOpen, let find else {
            return
        }
        let selection = code.carets.main.range
        run(.moving) { text, limit in
            try find.replacing(selection, in: text, limit: limit)
        } then: { [weak self] result in
            guard let self, let found = answer(result), let step = found else {
                return
            }
            guard let change = step.change else {
                if let next = step.next {
                    select(next)
                }
                return
            }
            let changes = NCodeChanges([change])
            let next = step.next.map { NCodeCarets(NCodeCaret($0)) } ?? code.carets
            make(changes, next.moved(by: changes))
            if step.next != nil {
                select(code.carets.main.range)
            }
        }
    }

    /// Every match that is there now, but those that were excluded, as one step to undo.
    public func replaceAll() {
        guard let code, code.isEditable, isOpen, let find else {
            return
        }
        run(.moving) { text, limit in
            try find.replacingAll(in: text, limit: limit)
        } then: { [weak self] result in
            guard let self, let all = answer(result), !all.isEmpty else {
                return
            }
            let changes = NCodeChanges(all)
            make(changes, code.carets.moved(by: changes))
            notice = "\(all.count.formatted()) replaced"
            showCount()
        }
    }

    private func make(_ changes: NCodeChanges, _ carets: NCodeCarets) {
        guard let code else {
            return
        }
        code.store.perform(changes.swaps(code.store.substring), in: code, carets: carets)
    }

    /// Leaves the selected match out and goes to the next one.
    public func exclude() {
        guard let code, isOpen, let find else {
            return
        }
        let selection = code.carets.main.range
        run(.moving) { text, limit in
            try !selection.isEmpty
                && find.first(from: selection.lowerBound, in: text, limit: limit)?.range == selection
        } then: { [weak self] result in
            guard let self, let isMatch = answer(result) else {
                return
            }
            if isMatch {
                excluded.append(selection)
                self.find?.excluded.insert(selection)
                version += 1
                code.needsDisplay = true
                count()
            }
            next()
        }
    }
}
