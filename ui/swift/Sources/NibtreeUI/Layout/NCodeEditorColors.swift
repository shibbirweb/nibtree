import AppKit
import NibtreeCode

/// Reads the colors of a text again after each change.
extension NCodeEditorStore {
    func color() {
        version += 1
        coloring?.cancel()
        // Words being composed keep the input method's underline.
        guard !views.allObjects.contains(where: { $0.hasMarkedText() }) else {
            return
        }
        let (language, turn) = (language, version)
        if language == .plain {
            // Nothing is read for it.
            apply(Array(repeating: .plain, count: storage.length))
            return
        }
        if storage.length <= Self.quickly {
            apply(NCodeHighlight.inks(storage.string, of: language))
            return
        }
        coloring = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            // Copied after the pause, not with each key.
            guard !Task.isCancelled, let source = self?.storage.string else {
                return
            }
            let next = await Task.detached { NCodeHighlight.inks(source, of: language) }.value
            if let self, turn == self.version {
                self.apply(next)
            }
        }
    }

    /// Changes only what has another ink now, so a key does not lay out the whole text again.
    private func apply(_ next: [NCodeInk]) {
        guard next.count == inks.count, next.count == storage.length else {
            return
        }
        guard let first = next.indices.first(where: { inks[$0] != next[$0] }) else {
            return
        }
        forgetBlocks(from: line(at: first))
        // New looks take back the layout, and macOS then scrolls to where it guesses the text is.
        views.allObjects.forEach { $0.onhold?() }
        storage.beginEditing()
        var start = 0
        while start < next.count {
            let ink = next[start]
            guard inks[start] != ink else {
                start += 1
                continue
            }
            var stop = start + 1
            while stop < next.count, next[stop] == ink, inks[stop] != ink {
                stop += 1
            }
            storage.setAttributes(attributes(ink), range: NSRange(location: start, length: stop - start))
            start = stop
        }
        storage.endEditing()
        inks = next
        stamp += 1
        // Brackets further down may have another color, though their inks stay.
        views.allObjects.forEach {
            $0.onrelease?([], false)
            $0.needsDisplay = true
            $0.onredraw?()
        }
    }
}
