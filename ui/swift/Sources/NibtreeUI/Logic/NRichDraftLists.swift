/// The lists a toolbar makes.
enum NRichList: Sendable {
    case bullets, numbers, tasks
}

/// Lists and quotes: into them, out of them, and one level deeper or back.
extension NRichDraft {
    // MARK: Levels

    /// Tab in an item: into the item before it.
    mutating func indent(_ index: Int) {
        guard let depth = document.blocks[index].itemDepth else {
            return
        }
        let group = document.group(index, depth: depth)
        let list = document.group(index, depth: depth - 1)
        guard group.lowerBound > list.lowerBound else {
            return
        }
        let before = document.blocks[group.lowerBound - 1].path
        let own = document.blocks[index].path
        let isNumbered = own[depth - 1].isNumbered
        var inner = document.container(.list(isNumbered: isNumbered, start: 1, isLoose: false))
        if before.count > depth + 1, before[depth + 1].isList, before[depth + 1].isNumbered == isNumbered {
            inner = before[depth + 1]
        }
        for other in group {
            let path = document.blocks[other].path
            document.blocks[other].path = Array(path[..<depth]) + [before[depth], inner] + Array(path[depth...])
        }
    }

    /// Shift+Tab, Return in an empty item and Backspace in a list's first one: an item leaves its list. What comes
    /// after it in an outer item goes along under it.
    mutating func outdent(_ index: Int) {
        guard let depth = document.blocks[index].itemDepth else {
            return
        }
        let group = document.group(index, depth: depth)
        let list = document.group(index, depth: depth - 1)
        let own = document.blocks[index].path
        var next = own[depth - 1]
        next.id = document.newId()
        if case .list(let isNumbered, let start, let isLoose) = next.kind, isNumbered {
            let place = NRichDocument.groups(document.blocks[list], depth: depth).firstIndex(of: group) ?? 0
            next.kind = .list(isNumbered: true, start: start + place, isLoose: isLoose)
        }
        if depth >= 3, own[depth - 2].isItem {
            let outer = document.group(index, depth: depth - 2)
            for other in group.lowerBound..<outer.upperBound {
                let path = document.blocks[other].path
                if other < group.upperBound {
                    document.blocks[other].path = Array(path[..<(depth - 2)]) + Array(path[depth...])
                } else {
                    document.blocks[other].path[depth - 2] = own[depth]
                    if other < list.upperBound {
                        document.blocks[other].path[depth - 1] = next
                    }
                }
            }
            return
        }
        for other in group.lowerBound..<list.upperBound {
            if other < group.upperBound {
                document.blocks[other].path.removeSubrange((depth - 1)...depth)
            } else {
                document.blocks[other].path[depth - 1] = next
            }
        }
    }

    /// Tab and Shift+Tab for every item the selection touches.
    mutating func shiftItems(deeper: Bool) {
        var items: [Int] = []
        for index in touched {
            if let depth = document.blocks[index].itemDepth,
                index == touched.lowerBound || document.group(index, depth: depth).lowerBound == index {
                items.append(index)
            }
        }
        // From the last, so an item leaves before the ones it would take along.
        for index in deeper ? items : items.reversed() {
            if deeper {
                indent(index)
            } else {
                outdent(index)
            }
        }
    }

    // MARK: Lists

    /// The list the block is an item of, and which kind it is.
    func list(_ index: Int) -> (depth: Int, list: NRichList)? {
        let block = document.blocks[index]
        guard let depth = block.itemDepth else {
            return nil
        }
        if case .item(.some) = block.path[depth].kind {
            return (depth - 1, .tasks)
        }
        return (depth - 1, block.path[depth - 1].isNumbered ? .numbers : .bullets)
    }

    /// Makes the touched blocks a list of this kind, or takes them out when they all are one.
    mutating func toggle(_ list: NRichList, start: Int = 1) {
        if touched.contains(where: { document.blocks[$0].cellDepth != nil }) {
            return
        }
        let found = touched.map { self.list($0) }
        if found.allSatisfy({ $0?.list == list }) {
            shiftItems(deeper: false)
            return
        }
        guard found.contains(where: { $0 == nil }) else {
            convert(to: list)
            return
        }
        let (range, depth) = wrapping()
        var container = document.container(.list(isNumbered: list == .numbers, start: start, isLoose: false))
        if range.lowerBound > 0, let last = document.blocks[range.lowerBound - 1].path.dropFirst(depth).first,
            last.isList, last.isNumbered == (list == .numbers), start == 1 || last.isNumbered,
            document.blocks[range.lowerBound - 1].path[..<depth] == document.blocks[range.lowerBound].path[..<depth] {
            // The list right above goes on.
            container = last
        }
        for group in NRichDocument.groups(document.blocks[range], depth: depth) {
            let item = document.container(.item(isDone: list == .tasks ? false : nil))
            for index in group {
                document.blocks[index].path.insert(contentsOf: [container, item], at: depth)
                if case .heading = document.blocks[index].kind {
                    document.blocks[index].kind = .paragraph
                }
            }
        }
    }

    private mutating func convert(to list: NRichList) {
        var lists: Set<Int> = []
        for index in touched {
            if let depth = document.blocks[index].itemDepth {
                lists.insert(document.blocks[index].path[depth - 1].id)
            }
        }
        for index in document.blocks.indices {
            for depth in document.blocks[index].path.indices.dropLast()
            where lists.contains(document.blocks[index].path[depth].id) {
                guard case .list(_, let start, let isLoose) = document.blocks[index].path[depth].kind,
                    case .item(let isDone) = document.blocks[index].path[depth + 1].kind
                else {
                    continue
                }
                document.blocks[index].path[depth].kind = .list(
                    isNumbered: list == .numbers, start: list == .numbers ? start : 1, isLoose: isLoose)
                document.blocks[index].path[depth + 1].kind = .item(
                    isDone: list == .tasks ? isDone ?? false : nil)
            }
        }
    }

    /// The touched blocks with the rest of what they are in, and the depth where something can go around them.
    private func wrapping() -> (range: Range<Int>, depth: Int) {
        let first = document.blocks[touched.lowerBound].path
        let last = document.blocks[touched.upperBound - 1].path
        var depth = zip(first, last).prefix { $0.id == $1.id }.count
        while depth > 0, first[depth - 1].isFrame {
            depth -= 1
        }
        let low = document.group(touched.lowerBound, depth: depth).lowerBound
        let high = document.group(touched.upperBound - 1, depth: depth).upperBound
        return (low..<high, depth)
    }

    // MARK: Quotes and tasks

    mutating func toggleQuote() {
        let depths = touched.map { index in document.blocks[index].path.lastIndex { $0.kind == .quote } }
        if let depth = depths[0], depths.allSatisfy({ $0 == depth }) {
            let group = document.group(touched.lowerBound, depth: depth)
            var rest = document.blocks[touched.lowerBound].path[depth]
            rest.id = document.newId()
            for index in touched.lowerBound..<max(group.upperBound, touched.upperBound) {
                if touched.contains(index) {
                    document.blocks[index].path.remove(at: depth)
                } else {
                    document.blocks[index].path[depth] = rest
                }
            }
            return
        }
        let (range, depth) = wrapping()
        let quote = document.container(.quote)
        for index in range {
            document.blocks[index].path.insert(quote, at: depth)
        }
    }

    /// Ticks or clears the task with this item.
    mutating func toggleTask(_ item: Int) {
        for index in document.blocks.indices {
            for depth in document.blocks[index].path.indices where document.blocks[index].path[depth].id == item {
                if case .item(let isDone?) = document.blocks[index].path[depth].kind {
                    document.blocks[index].path[depth].kind = .item(isDone: !isDone)
                }
            }
        }
    }
}

extension NRichContainer {
    var isNumbered: Bool {
        if case .list(true, _, _) = kind { true } else { false }
    }
}
