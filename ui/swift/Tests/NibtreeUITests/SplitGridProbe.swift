import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// Finds out why the editors were blank in the native app's pictures: what is drawn of a red view in a split grid,
/// alone and in an app shell, and with each of the grid's modifiers. It checks nothing, and goes once the cause is
/// known.
@Suite("Split grid probe", .serialized)
@MainActor
struct SplitGridProbe {
    private struct Cell: NGridGroup {
        let id: String
        let rect: NGridRect
    }

    private struct Keyboard<Content: View>: View {
        let content: Content
        @FocusState private var keyboard: String?

        var body: some View {
            content.focused($keyboard, equals: "a")
        }
    }

    private var red: some View {
        Color.red.layoutValue(key: NStackGrows.self, value: true)
    }

    private var column: some View {
        NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true, boxed: true) { red }
    }

    private func grid(_ look: NSplitGridStyle, count: Int = 1, hears: Bool) -> some View {
        let share = 1 / Double(count)
        let cells = (0..<count).map { index in
            Cell(id: "\(index)", rect: NGridRect(x: Double(index) * share, y: 0, width: share, height: 1))
        }
        let onFocus: ((String) -> Void)? = hears ? { _ in } : nil
        return NSplitGrid(groups: cells, look: look, focused: "0", onFocus: onFocus) { _, _ in red }
    }

    private func shell(_ look: NAppShellStyle, _ content: some View) -> some View {
        NAppShell(look: look, editor: { content })
    }

    /// The color at a quarter of a picture of `view`, by the views themselves and by their layers.
    private func show(_ name: String, _ view: some View) async throws {
        let host = NSHostingView(rootView: view.ignoresSafeArea())
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 600, height: 300)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))
        window.layoutIfNeeded()
        var drawn = "no picture"
        if let picture = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
            host.cacheDisplay(in: host.bounds, to: picture)
            drawn = color(picture)
        }
        var layered = "no layer"
        if let layer = host.layer,
            let picture = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 600, pixelsHigh: 300, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: picture)
        {
            layer.render(in: context.cgContext)
            layered = color(picture)
        }
        print("PROBE grid \(name) | views \(drawn) | layers \(layered)")
        window.contentView = NSView()
        window.close()
    }

    private func color(_ picture: NSBitmapImageRep) -> String {
        guard
            let color = picture.colorAt(x: picture.pixelsWide / 4, y: picture.pixelsHigh / 2)?
                .usingColorSpace(.sRGB)
        else {
            return "none"
        }
        let parts = [color.redComponent, color.greenComponent, color.blueComponent, color.alphaComponent]
        return parts.map { String(format: "%.2f", Double($0)) }.joined(separator: " ")
    }

    @Test("what is drawn of a group")
    func ways() async throws {
        for look in NSplitGridStyle.allCases {
            for hears in [false, true] {
                let name = "\(look) hears \(hears)"
                try await show(name, grid(look, hears: hears))
                try await show("\(name), two groups", grid(look, count: 2, hears: hears))
                try await show(
                    "\(name), measured",
                    grid(look, hears: hears).onGeometryChange(for: CGSize.self) { $0.size } action: { _ in })
                try await show("\(name), in a rounded shell", shell(.rounded, grid(look, hears: hears)))
                try await show("\(name), in a flat shell", shell(.flat, grid(look, hears: hears)))
            }
            try await show("column, \(look) clip", column.clipShape(NSplitGridClip(style: look)))
            try await show(
                "column, \(look) clip, focus",
                Keyboard(content: column.clipShape(NSplitGridClip(style: look))))
        }
        try await show("column", column)
        try await show("column, focus", Keyboard(content: column))
        try await show("column, contained", column.accessibilityElement(children: .contain))
        try await show(
            "column, focus, contained", Keyboard(content: column).accessibilityElement(children: .contain))
        try await show("column, hover", column.contentShape(Rectangle()).onContinuousHover { _ in })
        try await show("column in a rounded shell", shell(.rounded, column))
    }
}
