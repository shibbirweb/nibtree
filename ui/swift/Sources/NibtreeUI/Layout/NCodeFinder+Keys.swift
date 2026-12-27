import AppKit

/// The keys of the bar's fields (`keydown` of `findPanel.svelte.ts`).
extension NCodeFinder {
    private static let toggles: [UInt16: WritableKeyPath<NSearchOptions, Bool>] = [
        8: \.matchCase, 13: \.wholeWords, 7: \.regex,
    ]

    /// A key in one of the bar's fields: true when the bar used it. Those of the menu, such as Cmd+G, are left to it.
    public func press(_ event: NSEvent, in field: NFindField) -> Bool {
        guard !NFindBarWatch.isComposing(event) else {
            return false
        }
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let isCommand = flags.contains(.command) || flags.contains(.control)
        switch event.keyCode {
        case 53: close()
        // C, W and X by their places, as Option types other letters.
        case 8, 13, 7:
            guard flags == .option, let toggle = Self.toggles[event.keyCode] else {
                return false
            }
            options[keyPath: toggle].toggle()
        case 36, 76: return pressReturn(flags, isCommand: isCommand, in: field)
        case 48:
            guard !isCommand, !flags.contains(.option), isReplaceOpen else {
                return false
            }
            control.focus(field == .find ? .replace : .find, select: true)
        // F3
        case 99:
            guard flags.isSubset(of: .shift) else {
                return false
            }
            if flags.isEmpty {
                next()
            } else {
                previous()
            }
        default: return false
        }
        return true
    }

    private func pressReturn(
        _ flags: NSEvent.ModifierFlags, isCommand: Bool, in field: NFindField
    ) -> Bool {
        if field == .find, flags.contains(.option), !isCommand {
            selectAll()
        } else if field == .replace, isCommand, flags.contains(.shift) {
            replaceAll()
        } else if isCommand || flags.contains(.option) {
            return false
        } else if flags.contains(.shift) {
            previous()
        } else if field == .replace {
            replace()
        } else {
            next()
        }
        return true
    }
}
