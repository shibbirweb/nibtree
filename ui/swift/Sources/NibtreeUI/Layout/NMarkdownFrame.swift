import SwiftUI

/// What a page's layout hands its drawing and its clicks.
final class NMarkdownPlace: @unchecked Sendable {
    /// Where the page was placed, fractions kept.
    var origin = CGPoint.zero
    var width: CGFloat?
    var sheet: NMarkdownSheet?
    /// The folds the reader turned in it.
    var turned: Set<Int> = []
}

/// What of a page needs views of its own at its width.
struct NMarkdownNeeds: Equatable {
    /// The canvases that draw a page too tall for one; 1 for most.
    var bands = 1
    /// The blocks that scroll sideways.
    var wides: Set<Int> = []

    /// The height of one canvas: a drawing much taller than this has no room in a layer.
    static let band: CGFloat = 2000

    init() {}

    init(_ sheet: NMarkdownSheet) {
        bands = sheet.size.height > 2 * Self.band ? Int((sheet.size.height / Self.band).rounded(.up)) : 1
        wides = Set(sheet.wides.keys)
    }
}

/// Tells the view, once the layout under way is over, that its needs are others.
struct NMarkdownReport: @unchecked Sendable {
    let needs: Binding<NMarkdownNeeds>
    let known: NMarkdownNeeds

    func report(_ found: NMarkdownNeeds) {
        guard found != known else {
            return
        }
        DispatchQueue.main.async { MainActor.assumeIsolated { needs.wrappedValue = found } }
    }
}

enum NMarkdownPart: LayoutValueKey {
    case face, touch
    case wide(Int)

    static let defaultValue = NMarkdownPart.face
}

/// The page's room: as wide as offered and as tall as its sheet, with the canvas and the clicks over all of it and
/// each scroll view over its block.
struct NMarkdownFrame: Layout {
    let page: NMarkdownPage
    let place: NMarkdownPlace
    let turned: Set<Int>
    let report: NMarkdownReport

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated {
            page.sheet(width: offered ?? page.naturalWidth(turned: turned), turned: turned).size
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        MainActor.assumeIsolated {
            let sheet = page.sheet(width: bounds.width, turned: turned)
            place.sheet = sheet
            report.report(NMarkdownNeeds(sheet))
        }
        place.turned = turned
        place.origin = bounds.origin
        place.width = bounds.width
        for view in subviews {
            guard case .wide(let id) = view[NMarkdownPart.self] else {
                view.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
                continue
            }
            let rect = place.sheet?.wides[id]?.rect ?? .zero
            view.place(
                at: CGPoint(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY), anchor: .topLeading,
                proposal: ProposedViewSize(rect.size))
        }
    }
}

/// The page's drawing: one canvas, or a lazy column of them for a long page.
struct NMarkdownCanvas: View {
    let page: NMarkdownPage
    let place: NMarkdownPlace
    let turned: Set<Int>
    let marks: NMarkdownMarks
    let needs: NMarkdownNeeds

    var body: some View {
        if needs.bands == 1 {
            canvas(top: 0)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(0..<needs.bands, id: \.self) { band in
                    canvas(top: CGFloat(band) * NMarkdownNeeds.band).frame(height: NMarkdownNeeds.band)
                }
            }
        }
    }

    private func canvas(top: CGFloat) -> some View {
        let (page, place, turned, marks, wides) = (page, place, turned, marks, needs.wides)
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let sheet = place.sheet ?? page.sheet(width: size.width, turned: turned)
                NMarkdownInk(sheet: sheet, marks: marks, origin: place.origin, top: top, scrolling: wides)
                    .draw(context, size: size)
            }
        }
    }
}
