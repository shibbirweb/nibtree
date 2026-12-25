import NibtreeTokens
import SwiftUI

public enum NMediaKind: String, CaseIterable, Sendable { case image, pdf, binary }

/// A file that is not text: an image on a checkerboard with zoom controls, a PDF in the system's viewer, or a card for
/// any other file: the Swift side of ui/web `MediaView` (docs/components/MediaView.md). It fills the room it is given.
/// The bar shows `info` (an image adds its dimensions) and `actions`, such as Reveal in Finder; a card shows them under
/// the name. A `message` ("Loading...", an error) stands in the file's place.
///
/// `src` is a `data:` or a `file:` URL, as for `NImageCanvas`; an image that cannot be read says so. `zoom` is nil
/// while the image fits the view. Without a binding the view keeps its own.
public struct NMediaView<Actions: View>: View {
    public typealias Kind = NMediaKind

    private let kind: Kind
    private let src: String
    private let name: String
    private let info: String
    private let message: String
    private let bound: Binding<Double?>?
    private let actions: Actions
    /// The image's real size; nil for another kind, under a message, and for an image that cannot be read.
    private let natural: CGSize?
    /// Kept for as long as the view, so its canvas shares it instead of reading the file again.
    private let image: NCanvasImage?
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        /// The zoom without a binding.
        var zoom: Double?
        /// The bar's height as last laid out: more than one line in a narrow view.
        var barHeight = GMMediaViewTokens.barMinHeight
    }

    @State private var kept = Kept()
    private var barHeight: CGFloat { get { kept.barHeight } nonmutating set { kept.barHeight = newValue } }

    public init(
        kind: Kind, src: String = "", name: String, info: String = "", message: String = "",
        zoom: Binding<Double?>? = nil, @ViewBuilder actions: () -> Actions
    ) {
        self.kind = kind
        self.src = src
        self.name = name
        self.info = info
        self.message = message
        bound = zoom
        self.actions = actions()
        image = kind == .image && message.isEmpty ? NCanvasImage.load(src) : nil
        natural = image?.natural
    }

    private var zoom: Binding<Double?> { bound ?? $kept.zoom }

    public var body: some View {
        content
            .layoutValue(key: NStackGrows.self, value: true)
            .layoutValue(key: NStackShrinks.self, value: true)
            .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    @ViewBuilder
    private var content: some View {
        if let natural {
            // The room is known before anything is drawn, so the first frame already has the fitting zoom.
            NMediaRoom(natural: natural, zoom: zoom.wrappedValue, barHeight: barHeight) {
                GeometryReader { room in
                    picture(natural, room: room.size)
                }
            }
        } else if kind == .binary {
            if message.isEmpty {
                card
            } else {
                NMediaMessage(text: message, fills: true)
            }
        } else {
            NMediaViewLook.column {
                bar(fitted: 1)
                if kind == .pdf, message.isEmpty {
                    NMediaPdf(src: src, name: name)
                        .layoutValue(key: NStackGrows.self, value: true)
                        .layoutValue(key: NStackShrinks.self, value: true)
                } else {
                    NMediaMessage(text: message.isEmpty ? "This image could not be shown." : message)
                }
            }
        }
    }

    private func picture(_ natural: CGSize, room: CGSize) -> some View {
        let fitted = NMediaViewLook.fitted(natural, room: room, barHeight: barHeight)
        let zoom = zoom
        return NMediaViewLook.column {
            bar(fitted: fitted)
            NImageCanvas(
                src: src, alt: name, scale: zoom.wrappedValue ?? fitted,
                onMeasure: { _, box in
                    let height = room.height - box.height
                    if abs(height - barHeight) > 0.01 {
                        barHeight = height
                    }
                },
                onZoom: { up in zoom.wrappedValue = NZoom.next(zoom.wrappedValue ?? fitted, up: up) })
        }
    }

    private func bar(fitted: Double) -> some View {
        NMediaBar {
            NMediaBarFace()
            if kind == .image {
                NZoomBar(zoom: zoom, fitted: fitted, disabled: natural == nil)
            }
            // What follows the info stands at the end too, so it keeps its place without words.
            let words = NZoom.mediaInfo(natural, info)
            if words.isEmpty {
                Color.clear.frame(width: 0, height: 0).layoutValue(key: NMediaBarEnd.self, value: true)
            } else {
                NText(words, tone: .dim, size: .small).layoutValue(key: NMediaBarEnd.self, value: true)
            }
            actions
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preview")
    }

    private var card: some View {
        NMediaViewLook.card {
            NMediaCardWords(look: NMediaCardLook(name: name, info: info))
                .layoutValue(key: NStackAlignSelf.self, value: .stretch)
            actions
        }
        .accessibilityElement(children: .contain)
    }
}

extension NMediaView where Actions == EmptyView {
    /// A view with no buttons.
    public init(
        kind: Kind, src: String = "", name: String, info: String = "", message: String = "",
        zoom: Binding<Double?>? = nil
    ) {
        self.init(kind: kind, src: src, name: name, info: info, message: message, zoom: zoom) { EmptyView() }
    }
}
