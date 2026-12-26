import AppKit

/// An open dialog, popover, menu or palette of a window, as `NLayers` knows it.
@MainActor
protocol NLayer: AnyObject {
    /// Whether a point, from the top left of the window's content, is on the layer or on what opened it. A modal one
    /// covers the whole window.
    func holds(_ spot: CGPoint) -> Bool
    /// Whether `event` goes on to the app, after the layer used it: a key while it is on top, or a press on it or
    /// outside it, which may close it.
    func passes(_ event: NSEvent) -> Bool
}

/// The open layers of every window, the topmost last, and the one place that hears their keys and presses: what the
/// web does with its order in the page and `preventDefault`. A key goes to the layer on top only, so Escape closes one
/// at a time. A press goes down from the top to the layer it is in: it closes those above, and leaves that one and the
/// ones under it open.
@MainActor
enum NLayers {
    private struct Entry {
        weak var layer: (any NLayer)?
        weak var window: NSWindow?
        /// A dialog's layer; nil for a popover or a menu, which opens over whatever is there.
        let level: Double?
    }

    private static var entries: [Entry] = []
    /// It hears the app's events only while a layer is open.
    private static var monitor: Any?

    /// Puts `layer` on top of the window's layers, but a dialog under the dialogs with a higher `level`: a form that
    /// opens while an urgent question shows is behind it.
    static func open(_ layer: any NLayer, in window: NSWindow, level: Double? = nil) {
        remove(layer)
        let above = level.flatMap { level in
            entries.firstIndex { $0.window === window && ($0.level ?? 0) > level }
        }
        entries.insert(Entry(layer: layer, window: window, level: level), at: above ?? entries.endIndex)
        if monitor == nil {
            monitor = NSEvent.addLocalMonitorForEvents(
                matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
            ) { event in
                NLayers.passes(event) ? event : nil
            }
        }
    }

    static func close(_ layer: any NLayer) {
        remove(layer)
        if entries.isEmpty, let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    private static func remove(_ layer: any NLayer) {
        entries.removeAll { $0.layer == nil || $0.layer === layer }
    }

    static func isTop(_ layer: any NLayer, in window: NSWindow) -> Bool {
        top(in: window) === layer
    }

    /// The topmost open layer of `window`, if any.
    static func top(in window: NSWindow) -> (any NLayer)? {
        open(in: window).last
    }

    /// The open layers of `window`, the topmost last.
    static func open(in window: NSWindow) -> [any NLayer] {
        entries.compactMap { $0.window === window ? $0.layer : nil }
    }

    /// Whether `event` goes on to the app, after the layers of its window used it.
    static func passes(_ event: NSEvent) -> Bool {
        guard let window = event.window else {
            return true
        }
        // The layers as they were when it happened: closing one takes it out of the list.
        let layers = open(in: window)
        if event.type == .keyDown {
            return layers.last?.passes(event) ?? true
        }
        guard let spot = NPopoverWatch.spot(event.locationInWindow, in: window) else {
            return true
        }
        for layer in layers.reversed() {
            let isInside = layer.holds(spot)
            let goesOn = layer.passes(event)
            if isInside {
                return goesOn
            }
        }
        return true
    }
}
