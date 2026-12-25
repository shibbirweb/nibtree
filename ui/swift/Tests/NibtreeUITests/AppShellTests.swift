import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// ui/web logic/shellLayout.ts, and where AppShell.svelte's CSS puts the bars, panels, editors and handles.
@Suite("AppShell")
@MainActor
struct AppShellTests {
    private static let size = CGSize(width: 1000, height: 500)
    private static let bar = GMActivityBarTokens.width
    private static let gap = GMAppShellTokens.panelGap

    private func sideMax(_ body: CGFloat) -> CGFloat {
        NShellMath.sidePanelMax(body: body, bars: 80, otherPanel: 260, minMain: 360, minPanel: 200)
    }

    private func all(rounded: Bool) -> NShellPlaces {
        NShellPlan(rounded: rounded, sidebar: 210, right: 200, bottom: 100)
            .places(in: Self.size, leftBar: Self.bar, rightBar: Self.bar)
    }

    @Test("leaves the editors their minimum, but never offers less than the panel's own")
    func limits() {
        #expect(sideMax(1400) == 700)
        #expect(sideMax(600) == 200)
        #expect(NShellMath.bottomPanelMax(main: 700, minEditorHeight: 120, minPanel: 80) == 580)
        #expect(NShellMath.bottomPanelMax(main: 150, minEditorHeight: 120, minPanel: 80) == 80)
    }

    @Test("clamps a stored size to the limits, and keeps it before the shell is measured")
    func clamps() {
        #expect(NShellMath.clampPanel(900, min: 200, max: 700) == 700)
        #expect(NShellMath.clampPanel(100, min: 200, max: 700) == 200)
        #expect(NShellMath.clampPanel(260, min: 200, max: 700) == 260)
        #expect(NShellMath.clampPanel(900, min: 200, max: 0) == 900)
    }

    @Test("flat parts touch, but for the one point a handle takes")
    func flat() {
        let places = all(rounded: false)
        #expect(places.leftBar == CGRect(x: 0, y: 0, width: Self.bar, height: 500))
        #expect(places.sidebar == CGRect(x: Self.bar, y: 0, width: 210, height: 500))
        let left = Self.bar + 210 + 1
        let width = 1000 - left - 1 - 200 - Self.bar
        #expect(places.editor == CGRect(x: left, y: 0, width: width, height: 399))
        #expect(places.bottom == CGRect(x: left, y: 400, width: width, height: 100))
        #expect(places.right == CGRect(x: 1000 - Self.bar - 200, y: 0, width: 200, height: 500))
        #expect(places.rightBar?.maxX == 1000)
    }

    @Test("rounded panels sit a gap apart and off the bottom, the bars flush with the window's edges")
    func rounded() {
        let places = all(rounded: true)
        #expect(places.leftBar == CGRect(x: 0, y: 0, width: Self.bar, height: 500 - Self.gap))
        #expect(places.sidebar?.minX == Self.bar + Self.gap)
        #expect(places.editor.minX == Self.bar + 2 * Self.gap + 210)
        #expect(places.bottom?.minY == places.editor.maxY + Self.gap)
        #expect(places.bottom?.maxY == 500 - Self.gap)
        #expect(places.right?.minX == places.editor.maxX + Self.gap)
        #expect(places.rightBar?.minX == 1000 - Self.bar)
        let alone = NShellPlan(rounded: true).places(in: Self.size)
        #expect(alone.editor == CGRect(x: Self.gap, y: 0, width: 1000 - 2 * Self.gap, height: 500 - Self.gap))
    }

    @Test("the left panel gives way to the right one's stored width, then the right one to what is left")
    func narrow() {
        let places = NShellPlan(sidebar: 900, right: 300).places(in: Self.size)
        #expect(places.size(of: .sidebar) == 340)
        #expect(places.size(of: .right) == 300)
        let small = NShellPlan(sidebar: 900, right: 900).places(in: CGSize(width: 300, height: 500))
        #expect(small.size(of: .sidebar) == GMPanelMin.sidebar)
        #expect(small.size(of: .right) == GMPanelMin.sidebar)
        #expect(small.editor.width == 0)
    }

    @Test("a flat panel's line is inside its box, out of its content; a rounded one has none")
    func lines() {
        let flat = all(rounded: false)
        #expect(flat.line(of: .sidebar)?.maxX == flat.sidebar?.maxX)
        #expect(flat.content(of: .sidebar)?.width == 209)
        #expect(flat.content(of: .right)?.minX == flat.line(of: .right)?.maxX)
        #expect(flat.content(of: .bottom)?.minY == 401)
        let rounded = all(rounded: true)
        #expect(rounded.line(of: .sidebar) == nil)
        #expect(rounded.content(of: .right) == rounded.right)
    }

    @Test("a flat handle takes the point beside its panel; a rounded one's area starts where the gap does")
    func handles() {
        let flat = all(rounded: false)
        #expect(flat.handle(of: .sidebar)?.minX == flat.sidebar?.maxX)
        #expect(flat.handle(of: .right)?.minX == flat.editor.maxX)
        #expect(flat.handle(of: .bottom)?.minY == flat.editor.maxY)
        let rounded = all(rounded: true)
        let inset = (GMResizeHandleTokens.hitArea - 1) / 2
        #expect(rounded.handle(of: .right)?.minX == rounded.editor.maxX + inset)
        #expect(rounded.handle(of: .bottom)?.minY == rounded.editor.maxY + inset)
    }

    @Observable
    final class Panel {
        var isShown = false
    }

    private struct Shell: View {
        let panel: Panel

        var body: some View {
            NAppShell(
                sidebar: {
                    if panel.isShown {
                        Color.clear
                    }
                }, editor: { Color.clear }
            )
            .nibtreeTheme()
        }
    }

    /// How bright the shell is at a point 150 points down.
    private func brightness(_ host: NSView, x: CGFloat) throws -> CGFloat {
        host.layoutSubtreeIfNeeded()
        let picture = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: picture)
        let scale = CGFloat(picture.pixelsWide) / host.bounds.width
        let color = try #require(picture.colorAt(x: Int(x * scale), y: Int(150 * scale)))
        return try #require(color.usingColorSpace(.sRGB)).brightnessComponent
    }

    @Test("a panel that comes later brings its line, though nothing changes its size")
    func lineOfLaterPanel() async throws {
        let panel = Panel()
        let host = NSHostingView(rootView: Shell(panel: panel))
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 800, height: 300), styleMask: .borderless, backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        defer { window.close() }
        let line = CGFloat(NPanelPreset.sidebar.defaultSize) - 0.5
        #expect(try brightness(host, x: line) > 0.97)
        panel.isShown = true
        try await Task.sleep(for: .milliseconds(200))
        #expect(try brightness(host, x: line) < 0.95)
        #expect(try brightness(host, x: line - 5) > 0.97)
    }

    @Test("a slot is left out when it is not given or its `if` does not hold")
    func slots() {
        let missing: Text? = nil
        let nested: Text?? = .some(.none)
        #expect(NSlot.isLeftOut(EmptyView()))
        #expect(NSlot.isLeftOut(missing))
        #expect(NSlot.isLeftOut(nested))
        #expect(!NSlot.isLeftOut(Optional(Text("Files"))))
        #expect(!NSlot.isLeftOut(Text("Files")))
    }

    @Test("a banner in a rounded shell loses its line and gets the panels' corners")
    func banners() {
        let look = NNoticeLook(text: "Merging", tone: .danger, variant: .banner, icon: nil)
        #expect(look.bottom == 1)
        #expect(look.radius == 0)
        #expect(look.framed(true).bottom == 0)
        #expect(look.framed(true).radius == GMAppShellTokens.panelRadius)
    }

    @Test("rounds the corners of any banner in the rounded look, and none in the flat one")
    func anyBanner() throws {
        #expect(try cornerIsRed(.flat))
        #expect(try !cornerIsRed(.rounded))
    }

    /// Whether a red banner reaches into its own top left corner.
    private func cornerIsRed(_ look: NAppShellStyle) throws -> Bool {
        let shell = NAppShell(
            look: look, banners: { Color(red: 1, green: 0, blue: 0).frame(height: 40) }, editor: { Color.clear }
        )
        .frame(width: 600, height: 300)
        .nibtreeTheme()
        let image = try #require(ImageRenderer(content: shell).cgImage)
        let inset = look == .rounded ? Int(Self.gap) : 0
        let picture = NSBitmapImageRep(cgImage: image)
        let middle = try #require(picture.colorAt(x: 300, y: 20)?.usingColorSpace(.sRGB))
        #expect(middle.redComponent > 0.9 && middle.greenComponent < 0.3)
        let corner = try #require(picture.colorAt(x: inset, y: 0)?.usingColorSpace(.sRGB))
        return corner.greenComponent < 0.3
    }

    @Test("takes the room on offer, or its set height")
    func sizes() {
        let room = CGSize(width: 700, height: 600)
        let fills = NSHostingController(rootView: NAppShell(editor: { Text("Editor") })).sizeThatFits(in: room)
        #expect(fills == room)
        let small = NSHostingController(rootView: NAppShell(height: .small, editor: { Text("Editor") }))
        #expect(small.sizeThatFits(in: room) == CGSize(width: 700, height: GMViewHeight.small))
    }
}
