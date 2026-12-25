public struct WindowPosition: Codable, Hashable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct WindowSize: Codable, Hashable, Sendable {
    public let width: Double
    public let height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

/// Where a window or a screen is, in points.
public struct WindowBounds: Codable, Hashable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// The window book counts from the top left of the first screen, downward, as the current app does. AppKit counts from
/// the bottom left of the same screen, upward, and gives a window's bottom edge. Other screens may be left of the first
/// one, above or below it: they have negative numbers in one or both.
public enum WindowPlaces {
    /// A frame of AppKit as the book has it.
    public static func inBook(frame: WindowBounds, firstScreenHeight: Double) -> WindowBounds {
        let top = firstScreenHeight - (frame.y + frame.height)
        return WindowBounds(x: frame.x, y: top, width: frame.width, height: frame.height)
    }

    /// The frame of AppKit for a place in the book.
    public static func frame(position: WindowPosition, size: WindowSize, firstScreenHeight: Double) -> WindowBounds {
        let bottom = firstScreenHeight - position.y - size.height
        return WindowBounds(x: position.x, y: bottom, width: size.width, height: size.height)
    }
}
