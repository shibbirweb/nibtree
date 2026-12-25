import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

@Suite("MergeConnector")
struct MergeConnectorTests {
    private typealias Spot = NMergeConnectorLook.Spot

    private let ribbon = NConnectorRibbon(index: 1, kind: .conflict, aTop: 40, aBottom: 76, bTop: 30, bBottom: 48)

    @Test("a ribbon curves from its lines on the left to its lines on the right, as the web's path does")
    func ribbonPath() {
        let path = NMergeGeometry.ribbonPath(ribbon, width: 52)
        #expect(path.boundingBoxOfPath == CGRect(x: 0, y: 30, width: 52, height: 46))
        #expect(path.contains(CGPoint(x: 0.5, y: 60)))
        #expect(!path.contains(CGPoint(x: 51.5, y: 60)))
        #expect(path.contains(CGPoint(x: 51.5, y: 40)))
        // Halfway, the curves are halfway between both sides: 35 to 62.
        #expect(!path.contains(CGPoint(x: 26, y: 34)))
        #expect(path.contains(CGPoint(x: 26, y: 36)))
        #expect(path.contains(CGPoint(x: 26, y: 61)))
        #expect(!path.contains(CGPoint(x: 26, y: 63)))
    }

    @Test("it is narrow without a handler, and apply is next to its own pane")
    func actions() {
        #expect(look(applies: false).width == 32)
        #expect(look(applies: false).spots.isEmpty)
        #expect(look().width == 52)
        #expect(look(ignores: true, reverts: true).actions == [.apply, .revert, .ignore])
        #expect(look(side: .right, ignores: true, reverts: true).actions == [.ignore, .revert, .apply])
        #expect(look(ignores: true).spots.map(\.index) == [1, 1])
    }

    @Test("the buttons start at the chunk's first line, but stay inside the column")
    func buttonTop() {
        #expect(NMergeConnectorLook.buttonTop(40, height: 120) == 41)
        #expect(NMergeConnectorLook.buttonTop(-30, height: 120) == 2)
        #expect(NMergeConnectorLook.buttonTop(119, height: 120) == 101)
        #expect(NMergeConnectorLook.buttonTop(-30, height: 0) == -29)
        #expect(NMergeConnectorLook.buttonTop(5, height: 10) == 2)
    }

    @Test("the left side's buttons start at its edge and its lines, the right side's end at theirs")
    func frames() {
        let left = look(ignores: true)
        #expect(left.frame(of: ribbon, place: 0, height: 120) == CGRect(x: 2, y: 41, width: 18, height: 17))
        #expect(left.frame(of: ribbon, place: 1, height: 120) == CGRect(x: 22, y: 41, width: 18, height: 17))
        let right = look(side: .right, ignores: true)
        #expect(right.frame(of: ribbon, place: 0, height: 120) == CGRect(x: 12, y: 31, width: 18, height: 17))
        #expect(right.frame(of: ribbon, place: 1, height: 120) == CGRect(x: 32, y: 31, width: 18, height: 17))
    }

    @Test("a point finds the button on top, and none between or beside them")
    func hits() {
        let below = NConnectorRibbon(index: 2, kind: .added, aTop: 42, aBottom: 60, bTop: 42, bBottom: 60)
        let both = look(ribbons: [ribbon, below], ignores: true)
        #expect(both.spot(at: CGPoint(x: 5, y: 41.5), height: 120) == Spot(index: 1, action: .apply))
        #expect(both.spot(at: CGPoint(x: 5, y: 50), height: 120) == Spot(index: 2, action: .apply))
        #expect(both.spot(at: CGPoint(x: 30, y: 50), height: 120) == Spot(index: 2, action: .ignore))
        #expect(both.spot(at: CGPoint(x: 21, y: 50), height: 120) == nil)
        #expect(both.spot(at: CGPoint(x: 5, y: 90), height: 120) == nil)
    }

    @Test("titles name the side, say Append for an added pair, and give way to the caller's")
    func titles() {
        let appended = NConnectorRibbon(
            index: 3, kind: .added, aTop: 0, aBottom: 18, bTop: 0, bBottom: 0, append: true)
        let plain = look(ribbons: [ribbon, appended], ignores: true, reverts: true)
        #expect(plain.title(Spot(index: 1, action: .apply)) == "Apply left change")
        #expect(plain.title(Spot(index: 3, action: .apply)) == "Append left change")
        #expect(plain.title(Spot(index: 1, action: .ignore)) == "Ignore left change")
        #expect(plain.title(Spot(index: 1, action: .revert)) == "Revert left change")
        let named = look(ribbons: [appended], reverts: true, applyTitle: "Stage", revertTitle: "Undo")
        #expect(named.title(Spot(index: 3, action: .apply)) == "Stage")
        #expect(named.title(Spot(index: 3, action: .revert)) == "Undo")
    }

    @Test("ribbons fade between the old side's red and the new side's green, or take their kind's color")
    func colors() {
        #expect(NMergeConnectorLook.stops(.kinds, edge: false)?.left == nil)
        #expect(NMergeConnectorLook.stops(.oldToNew, edge: false)?.left == .diffRemoved)
        #expect(NMergeConnectorLook.stops(.oldToNew, edge: true)?.right == .diffAddedEdge)
        #expect(NMergeConnectorLook.stops(.newToOld, edge: false)?.left == .diffAdded)
        #expect(NMergeConnectorLook.stops(.newToOld, edge: true)?.right == .danger)
        #expect(NMergeConnectorLook.ink(.apply, kind: .deleted, lit: true) == .diffDeletedEdge)
        #expect(NMergeConnectorLook.ink(.ignore, kind: .deleted, lit: false) == .textDim)
        #expect(NMergeConnectorLook.ink(.revert, kind: .deleted, lit: true) == .danger)
    }

    private func look(
        ribbons: [NConnectorRibbon]? = nil, side: NConnectorSide = .left, applies: Bool = true, ignores: Bool = false,
        reverts: Bool = false, applyTitle: String? = nil, revertTitle: String? = nil
    ) -> NMergeConnectorLook {
        NMergeConnectorLook(
            ribbons: ribbons ?? [ribbon], side: side, applies: applies, ignores: ignores, reverts: reverts,
            applyTitle: applyTitle, revertTitle: revertTitle, colors: .kinds)
    }
}
