import AppKit
import NibtreeKit

/// A picture of what a window shows, made by its views themselves, so it needs no permission to record the screen.
/// `ImageRenderer` cannot do it: it draws no scroll view.
@MainActor
public enum WindowPicture {
    /// Pixels for each point, as on a Retina screen and in the current app's pictures.
    public static let scale: CGFloat = 2

    public static func draw(_ window: MainWindow) throws -> NSBitmapImageRep {
        window.layoutIfNeeded()
        guard let content = window.contentView else {
            throw SceneProblem("The window has no content")
        }
        let size = content.bounds.size
        guard
            let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0),
            // The colors stay what the theme says, whatever screen the machine has.
            let picture = bitmap.retagging(with: .sRGB)
        else {
            throw SceneProblem("No room for a picture of \(size)")
        }
        picture.size = size
        content.cacheDisplay(in: content.bounds, to: picture)
        return picture
    }

    public static func png(_ picture: NSBitmapImageRep) throws -> Data {
        guard let png = picture.representation(using: .png, properties: [:]) else {
            throw SceneProblem("The picture cannot be written as PNG")
        }
        return png
    }
}
