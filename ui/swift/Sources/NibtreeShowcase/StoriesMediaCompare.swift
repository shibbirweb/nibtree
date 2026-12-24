import Foundation
import NibtreeUI
import SwiftUI

/// Two versions of a picture to zoom and scroll together, one that was added, and one that cannot be read, whose side
/// then says so.
struct MediaCompareStory: View {
    private static let hill = """
        <svg xmlns="http://www.w3.org/2000/svg" width="320" height="200" viewBox="0 0 320 200">
        <rect x="8" y="8" width="304" height="184" rx="24" fill="#2f9e58"/>
        <circle cx="220" cy="80" r="40" fill="#ffd34e"/>
        </svg>
        """
    private static let after = "data:image/svg+xml;base64," + Data(hill.utf8).base64EncodedString()

    @State private var zoom: Double?
    @State private var failed = false

    private var missing: NCompareSide {
        failed
            ? NCompareSide("Old", kind: .none, message: "This image could not be shown.")
            : NCompareSide("Old", kind: .image, src: "file:///missing.png")
    }

    var body: some View {
        let new = NCompareSide("New", kind: .image, src: Self.after, info: "21 KB")
        NStack(gap: .md) {
            NText("Zoom: \(zoom.map(NZoom.label) ?? "fit") (Cmd + wheel zooms too)", tone: .dim)
            NMediaCompare(
                sides: (NCompareSide("Old", kind: .image, src: ImageCanvasStory.src, info: "18 KB"), new),
                zoom: $zoom
            )
            .frame(height: 260)
            NMediaCompare(sides: (NCompareSide("Old", kind: .none, message: "Added here"), new))
                .frame(height: 260)
            NMediaCompare(sides: (missing, new), onError: { side in failed = side == 0 })
                .frame(height: 260)
        }
        .frame(width: 560)
    }
}
