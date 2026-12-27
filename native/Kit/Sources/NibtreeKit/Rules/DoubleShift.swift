/// Hears two quick taps of Shift alone, which open Search Everywhere (`src/lib/search/doubleShift.ts`). It gets every
/// key of a window with its time in seconds.
public struct DoubleShift: Sendable {
    /// Between the two taps, and for how long one may hold the key.
    static let longest = 0.35

    /// When the Shift that is held went down, unless something spoiled it.
    private var downAt: Double?
    /// When the last tap ended.
    private var lastTapAt: Double?
    /// The Shift keys that are held, by their numbers.
    private var held: Set<UInt16> = []

    public init() {}

    /// Another key went down, or a button of the mouse: neither the tap under way nor the one before counts.
    public mutating func spoil() {
        (downAt, lastTapAt) = (nil, nil)
    }

    /// Forgets everything, as when the window loses the keyboard.
    public mutating func reset() {
        self = DoubleShift()
    }

    /// Keys that only say that they changed, as macOS tells of Shift, Command and the others: `isDown` is whether any
    /// Shift is held now. True when this one ends the second tap.
    public mutating func changed(
        key: UInt16, isShiftDown: Bool, isOtherHeld: Bool, isComposing: Bool = false, at time: Double
    ) -> Bool {
        guard Self.keys.contains(key) else {
            spoil()
            return false
        }
        let isDown = isShiftDown && !held.contains(key)
        if isDown {
            held.insert(key)
        } else if isShiftDown {
            held.remove(key)
        } else {
            held = []
        }
        guard !isComposing else {
            spoil()
            return false
        }
        return isDown ? pressed(isOtherHeld: isOtherHeld, at: time) : released(isOtherHeld: isOtherHeld, at: time)
    }

    /// The left and the right one.
    private static let keys: Set<UInt16> = [56, 60]

    private mutating func pressed(isOtherHeld: Bool, at time: Double) -> Bool {
        if isOtherHeld {
            spoil()
            return false
        }
        if let last = lastTapAt, time - last > Self.longest {
            lastTapAt = nil
        }
        downAt = time
        return false
    }

    private mutating func released(isOtherHeld: Bool, at time: Double) -> Bool {
        let start = downAt
        downAt = nil
        guard let start, !isOtherHeld, time - start <= Self.longest else {
            lastTapAt = nil
            return false
        }
        if let last = lastTapAt, start - last <= Self.longest {
            lastTapAt = nil
            return true
        }
        lastTapAt = time
        return false
    }
}
