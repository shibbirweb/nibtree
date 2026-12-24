import NibtreeUI
import SwiftUI

/// An image to zoom with the bar, Cmd or Ctrl + wheel, or a pinch, an image that cannot be read, and a card for a file
/// that is neither an image nor a PDF.
struct MediaViewStory: View {
    @State private var zoom: Double?
    @State private var reveals = 0

    var body: some View {
        NStack(gap: .md) {
            NText("Zoom: \(zoom.map(NZoom.label) ?? "fit") (Cmd + wheel zooms too)", tone: .dim)
            NCard(label: "Image") {
                NMediaView(
                    kind: .image, src: ImageCanvasStory.src, name: "hill.svg", info: "18 KB", zoom: $zoom
                ) {
                    NButton("Reveal in Finder", size: .tiny) { reveals += 1 }
                }
                .frame(height: 260)
            }
            NCard(label: "Missing image") {
                NMediaView(kind: .image, src: "file:///missing.png", name: "missing.png")
                    .frame(height: 90)
            }
            NCard(label: "Binary file") {
                NMediaView(kind: .binary, name: "storefront.sqlite", info: "SQLite database, 2.4 MB") {
                    NButton("Reveal in Finder", size: .tiny) { reveals += 1 }
                }
            }
            NText("Revealed \(reveals) times", tone: .dim)
        }
        .frame(width: 420)
    }
}
