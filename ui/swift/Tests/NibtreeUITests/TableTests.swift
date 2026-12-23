import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NTable around its cells: the columns' widths, a cell's views, the table's size, and the row under the pointer.
@Suite("Table")
@MainActor
struct TableTests {
    private let columns = [
        NDataColumn(id: "path", label: "Name", width: .fill),
        NDataColumn(id: "kind", label: "Kind", width: .side),
        NDataColumn(id: "done", label: "Done", width: .xsmall),
    ]

    private func table(_ count: Int) -> some View {
        NTable(columns: columns, rows: Array(0..<count), rowKey: { String($0) }, label: "Files") { row, column in
            NText("\(column.id) \(row)")
        }
    }

    private func size(_ view: some View, width: CGFloat = 400, room: CGFloat = 1000) -> CGSize {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: room))
    }

    @Test("named columns keep their width and the fill columns share the rest")
    func widths() {
        #expect(NTableColumns.widths([.fill, .side, .xsmall], room: 400, gap: 8) == [172, 130, 82])
        #expect(NTableColumns.widths([.fill, .small, .fill], room: 326, gap: 8) == [100, 110, 100])
        #expect(NTableColumns.widths([.fill, .large], room: 100, gap: 8) == [0, 220])
        #expect(NTableColumns.widths([], room: 100, gap: 8).isEmpty)
    }

    @Test("a row's columns start after the padding, one gap apart")
    func tracks() {
        let tracks = NTableLook(columns: columns, count: 0).tracks(width: 420)
        #expect(tracks.map(\.left) == [10, 190, 328])
        #expect(tracks.map(\.width) == [172, 130, 82])
    }

    @Test("a cell's views shrink in proportion, except one that cannot, and a growing one takes the rest")
    func fit() {
        let views = [CGSize(width: 16, height: 16), CGSize(width: 100, height: 14), CGSize(width: 60, height: 14)]
        let fixed = [true, false, false]
        let measure = { (index: Int, width: CGFloat) in
            CGSize(width: fixed[index] ? 16 : width, height: views[index].height)
        }
        let still = [false, false, false]
        #expect(NTableColumns.fit(views, grows: still, room: 200, measure: measure) == views)
        let tight = NTableColumns.fit(views, grows: still, room: 96, measure: measure)
        #expect(tight.map(\.width) == [16, 50, 30])
        let grown = NTableColumns.fit(views, grows: [false, true, false], room: 200, measure: measure)
        #expect(grown.map(\.width) == [16, 124, 60])
    }

    @Test("the header and each row are 28 points, in a border")
    func height() {
        let loose = { (count: Int) in table(count).fixedSize(horizontal: false, vertical: true) }
        #expect(size(loose(3)) == CGSize(width: 400, height: 4 * GMTableTokens.rowHeight + 2))
        #expect(size(loose(0)).height == GMTableTokens.rowHeight + 2)
    }

    @Test("it fills its parent, and in a stack gives way to what stands below it")
    func fills() {
        #expect(size(table(2), room: 300).height == 300)
        let stack = NStack(gap: .none, grow: true) {
            table(40)
            NRow { NText("below") }
        }
        #expect(size(stack, room: 200).height == 200)
    }

    @Test("it scrolls once its rows or its named columns do not fit")
    func overflows() {
        let look = NTableLook(columns: columns, count: 3)
        #expect(!look.overflows(CGSize(width: 250, height: 114)))
        #expect(look.overflows(CGSize(width: 250, height: 100)))
        #expect(look.overflows(CGSize(width: 240, height: 114)))
    }

    @Test("the pointer finds the row under it, never the header or a row scrolled under it")
    func rowAt() {
        let look = NTableLook(columns: columns, count: 3)
        #expect(look.row(at: 27) == nil)
        #expect(look.row(at: 28) == 0)
        #expect(look.row(at: 111) == 2)
        #expect(look.row(at: 112) == nil)
        #expect(look.row(at: 40, scrolled: 28) == nil)
        #expect(look.row(at: 57, scrolled: 28) == 1)
    }

    @Test("a long table's canvases cover 200 rows each")
    func chunks() {
        #expect(NTableLook(columns: columns, count: 450).chunks == [0..<200, 200..<400, 400..<450])
        #expect(NTableLook(columns: columns, count: 0).chunks.isEmpty)
    }
}
