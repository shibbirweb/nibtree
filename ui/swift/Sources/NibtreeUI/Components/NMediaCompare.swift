import NibtreeTokens
import SwiftUI

/// One version in an `NMediaCompare`. `src` is a `data:` or a `file:` URL, as for `NImageCanvas`; without one, and for
/// the kind `none`, the side shows its `message`, such as "Added here".
public struct NCompareSide: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable { case image, pdf, none }

    let label: String
    let kind: Kind
    let src: String
    let info: String
    let message: String

    public init(_ label: String, kind: Kind, src: String = "", info: String = "", message: String = "") {
        self.label = label
        self.kind = kind
        self.src = src
        self.info = info
        self.message = message
    }

    /// The side shows a file, not its message.
    var hasFile: Bool { kind != .none && !src.isEmpty }
    var hasImage: Bool { kind == .image && !src.isEmpty }
}

/// Two versions of an image or PDF side by side, such as a binary file's change: the Swift side of ui/web
/// `MediaCompare` (docs/components/MediaCompare.md). Each side has a head with its name and size; the images share one
/// zoom and scroll together. It fills the room it is given.
///
/// `zoom` is nil while both images fit; without a binding the view keeps its own. An image that cannot be read calls
/// `onError` with its side (0 old, 1 new), so the caller can pass that side a message. One canvas draws the bar's
/// band, the heads and the messages.
public struct NMediaCompare: View {
    private let sides: [NCompareSide]
    private let look: NMediaCompareLook
    /// Kept for as long as the view, so the canvases share them instead of reading the files again.
    private let images: [NCanvasImage?]
    private let bound: Binding<Double?>?
    private let onError: ((Int) -> Void)?
    @State private var own: Double?
    @State private var scroll = NCompareScroll()

    public init(
        sides: (NCompareSide, NCompareSide), zoom: Binding<Double?>? = nil, onError: ((Int) -> Void)? = nil
    ) {
        self.sides = [sides.0, sides.1]
        images = self.sides.map { $0.hasImage ? NCanvasImage.load($0.src) : nil }
        look = NMediaCompareLook(sides: self.sides, naturals: images.map { $0?.natural })
        bound = zoom
        self.onError = onError
    }

    private var zoom: Binding<Double?> { bound ?? $own }

    public var body: some View {
        content
            .layoutValue(key: NStackGrows.self, value: true)
            .layoutValue(key: NStackShrinks.self, value: true)
            .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    @ViewBuilder
    private var content: some View {
        if look.fitsBoth {
            // The room is known before anything is drawn, so the first frame already has the fitting zoom.
            NMediaCompareRoom(look: look, zoom: zoom.wrappedValue) {
                GeometryReader { room in
                    compare(fitted: look.fitted(room.size))
                }
            }
        } else {
            compare(fitted: 1)
        }
    }

    private func compare(fitted: Double) -> some View {
        NMediaCompareLayout(look: look, zoom: zoom.wrappedValue) {
            NMediaCompareFace(look: look)
            if look.hasBar {
                bar(fitted: fitted)
            }
            file(0, fitted: fitted)
            file(1, fitted: fitted)
        }
    }

    private func bar(fitted: Double) -> some View {
        let row = NStackLayout(
            axis: .horizontal, spacing: GMMediaViewTokens.barGapX, align: .center, justify: .start)
        return row {
            NZoomBar(
                zoom: zoom, fitted: fitted, disabled: !look.hasNatural, fitTitle: "Fit both images in the view",
                actualTitle: "Show both images at their real size")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preview")
    }

    /// A side's file; nothing for a side with a message, which the face draws.
    @ViewBuilder
    private func file(_ index: Int, fitted: Double) -> some View {
        let side = sides[index]
        if side.hasImage {
            NImageCanvas(
                src: side.src, alt: side.label, scale: zoom.wrappedValue ?? fitted,
                onZoom: { up in zoom.wrappedValue = NZoom.next(zoom.wrappedValue ?? fitted, up: up) },
                onScroll: { scroll.scrolled(index) },
                onError: { onError?(index) }
            )
            .control(scroll.controls[index])
        } else if side.hasFile {
            NMediaPdf(src: side.src, name: side.label)
        }
    }
}

/// Keeps the two images at the same place: scrolling one scrolls the other, and the echo of that scroll is ignored.
@MainActor
final class NCompareScroll {
    let controls = [NImageCanvasControl(), NImageCanvasControl()]
    private var echo: Int?

    func scrolled(_ index: Int) {
        if echo == index {
            echo = nil
            return
        }
        guard let from = place(index), let to = place(1 - index) else {
            return
        }
        let corner = NZoom.syncedScroll(from: from, to: to)
        guard to.seen.origin != corner else {
            return
        }
        echo = 1 - index
        controls[1 - index].scroll(to: corner)
        // The other side tells its scroll on the main queue, before this; when it did not move, nothing is told.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.echo = nil }
        }
    }

    private func place(_ index: Int) -> NZoom.Scrolled? {
        guard let seen = controls[index].seen, let page = controls[index].page else {
            return nil
        }
        return NZoom.Scrolled(seen: seen, page: page)
    }
}
