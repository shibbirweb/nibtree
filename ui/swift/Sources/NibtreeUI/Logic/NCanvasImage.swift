import AppKit
import ImageIO

/// The picture an `NImageCanvas` shows, read from its URL: a `data:` or a `file:` one, since nothing here waits for a
/// network. Canvases of the same URL share it while one of them is on screen, and it goes with the last of them (the
/// web's `releaseMedia`). A bitmap's real size is its pixels, turned the way its camera was held; other pictures AppKit
/// reads (SVG) stay drawings, sharp at every zoom.
final class NCanvasImage: @unchecked Sendable {
    /// The real size, or nil when the picture could not be read.
    let natural: CGSize?
    private let bitmap: CGImage?
    private let drawing: NSImage?

    init(_ data: Data?) {
        let bitmap = data.flatMap(NCanvasImage.upright)
        let drawing = bitmap == nil ? data.flatMap(NCanvasImage.drawn) : nil
        self.bitmap = bitmap
        self.drawing = drawing
        natural = bitmap.map { CGSize(width: $0.width, height: $0.height) } ?? drawing?.size
    }

    private struct Kept {
        weak var image: NCanvasImage?
    }

    private final class Store: @unchecked Sendable {
        let lock = NSLock()
        var images: [String: Kept] = [:]
    }

    private static let store = Store()

    /// The picture at `src`, read once while any canvas shows it.
    static func load(_ src: String) -> NCanvasImage {
        store.lock.lock()
        defer { store.lock.unlock() }
        if let image = store.images[src]?.image {
            return image
        }
        let image = NCanvasImage(data(src))
        store.images = store.images.filter { $0.value.image != nil }
        store.images[src] = Kept(image: image)
        return image
    }

    /// The bytes behind a URL. A file URL's query is not part of the path, so it can tell versions of a file apart.
    static func data(_ src: String) -> Data? {
        if src.hasPrefix("data:") {
            guard let comma = src.firstIndex(of: ",") else {
                return nil
            }
            let body = String(src[src.index(after: comma)...])
            if src[..<comma].hasSuffix(";base64") {
                return Data(base64Encoded: body, options: .ignoreUnknownCharacters)
            }
            return body.removingPercentEncoding.map { Data($0.utf8) }
        }
        guard let url = URL(string: src), url.isFileURL else {
            return nil
        }
        return try? Data(contentsOf: URL(fileURLWithPath: url.path), options: .mappedIfSafe)
    }

    /// The first picture of a bitmap file, upright.
    private static func upright(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else {
            return nil
        }
        let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        guard let turn = info?[kCGImagePropertyOrientation] as? Int, turn != 1,
            let width = info?[kCGImagePropertyPixelWidth] as? Int,
            let height = info?[kCGImagePropertyPixelHeight] as? Int
        else {
            return CGImageSourceCreateImageAtIndex(source, 0, nil)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(width, height),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func drawn(_ data: Data) -> NSImage? {
        guard let image = NSImage(data: data), image.size.width > 0, image.size.height > 0 else {
            return nil
        }
        return image
    }

    /// Draws the picture over `rect`, in a context whose y runs down.
    func draw(in rect: CGRect, context cg: CGContext) {
        if let bitmap {
            cg.saveGState()
            cg.interpolationQuality = .default
            cg.translateBy(x: rect.minX, y: rect.maxY)
            cg.scaleBy(x: 1, y: -1)
            cg.draw(bitmap, in: CGRect(origin: .zero, size: rect.size))
            cg.restoreGState()
        } else if let drawing {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
            drawing.draw(
                in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}
