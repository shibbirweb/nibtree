import Foundation
import NibtreeUI
import SwiftUI

/// A picture with a transparent edge, zoomed with the bar, Cmd or Ctrl + wheel, or a pinch. Zoomed past the box it
/// scrolls, and the line below follows. The second canvas cannot read its file and says so.
struct ImageCanvasStory: View {
    private static let palm = """
        <svg xmlns="http://www.w3.org/2000/svg" width="240" height="160" viewBox="0 0 240 160">
        <rect x="8" y="8" width="224" height="144" rx="24" fill="#3574f0"/>
        <circle cx="76" cy="72" r="32" fill="#ffd34e"/>
        <path d="M24 152 L104 88 L148 124 L184 96 L216 152 Z" fill="#2f9e58"/>
        </svg>
        """
    private static let src = "data:image/svg+xml;base64," + Data(palm.utf8).base64EncodedString()

    @State private var zoom: Double?
    @State private var natural: CGSize?
    @State private var box = CGSize.zero
    @State private var control = NImageCanvasControl()
    @State private var corner = CGPoint.zero
    @State private var failed = false

    private var fitted: Double {
        // The canvas's padding stays around a fitted image.
        NZoom.fit(natural, box: CGSize(width: box.width - 32, height: box.height - 32))
    }

    private var size: String {
        natural.map { "\(Int($0.width)) x \(Int($0.height)) px" } ?? "measuring"
    }

    var body: some View {
        let shown = zoom ?? fitted
        NStack(gap: .md) {
            NStack(direction: .row, gap: .xs, align: .center) {
                NZoomBar(zoom: $zoom, fitted: fitted, disabled: natural == nil)
            }
            NImageCanvas(
                src: Self.src, alt: "A hill under the sun", scale: shown,
                onMeasure: { size, room in
                    natural = size
                    box = room
                },
                onZoom: { up in zoom = NZoom.next(shown, up: up) },
                onScroll: { corner = control.seen?.origin ?? .zero }
            )
            .control(control)
            .frame(height: 240)
            NText("Image: \(size), scrolled to \(Int(corner.x)), \(Int(corner.y))", tone: .dim)
            NImageCanvas(src: "file:///missing.png", alt: "A missing image", onError: { failed = true })
                .frame(height: 64)
            NText(failed ? "This image could not be shown." : "Loading", tone: .dim)
        }
        .frame(width: 360)
    }
}
