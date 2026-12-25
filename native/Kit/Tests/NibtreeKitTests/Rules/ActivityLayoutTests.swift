import Testing

@testable import NibtreeKit

/// The cases of `ui/web/src/lib/logic/activityLayout.test.ts`. An icon it does not know cannot be asked for here.
@Suite("Activity layout")
struct ActivityLayoutTests {
    private func moved(_ activity: Activity, to slot: ActivitySlot, at index: Int? = nil) -> ActivityLayout {
        var layout = ActivityLayout.usual
        layout.move(activity, to: slot, at: index)
        return layout
    }

    @Test("moves an icon to the end of another slot")
    func toTheEnd() {
        let layout = moved(.changes, to: .rightTop)
        #expect(layout[.leftTop] == [.branches, .log])
        #expect(layout[.rightTop] == [.files, .ai, .changes])
        #expect(layout.slot(of: .changes) == .rightTop)
    }

    @Test("puts it at a position, also in an empty slot")
    func atPosition() {
        #expect(moved(.log, to: .rightTop, at: 0)[.rightTop] == [.log, .files, .ai])
        var emptied = moved(.notifications, to: .leftBottom)
        #expect(emptied[.rightBottom].isEmpty)
        emptied.move(.files, to: .rightBottom, at: 3)
        #expect(emptied[.rightBottom] == [.files])
    }

    @Test("reorders inside a slot, counting the gap the icon leaves")
    func inside() {
        #expect(moved(.changes, to: .leftTop, at: 2)[.leftTop] == [.branches, .changes, .log])
        #expect(moved(.changes, to: .leftTop, at: 3)[.leftTop] == [.branches, .log, .changes])
        #expect(moved(.log, to: .leftTop, at: 0)[.leftTop] == [.log, .changes, .branches])
        // Dropped where it is, and moved to the slot it is in.
        #expect(moved(.branches, to: .leftTop, at: 1) == .usual)
        #expect(moved(.branches, to: .leftTop, at: 2) == .usual)
        #expect(moved(.changes, to: .leftTop)[.leftTop] == [.branches, .log, .changes])
    }

    @Test("has every icon once, whatever moves")
    func complete() {
        var layout = ActivityLayout.usual
        for activity in Activity.allCases {
            for slot in ActivitySlot.allCases {
                layout.move(activity, to: slot, at: 1)
                #expect(layout.slot(of: activity) == slot)
                let all = ActivitySlot.allCases.flatMap { layout[$0] }
                #expect(all.count == Activity.allCases.count && Set(all).count == all.count)
            }
        }
        #expect(ActivityLayout(reading: layout.json) == layout)
    }

    @Test("gives the usual places for anything that is no layout")
    func safe() {
        let broken: [JSONValue?] = [
            nil, JSONValue.null, JSONValue.string("left"), JSONValue.object([:]),
            JSONValue.object(["left-top": .number(1)]),
        ]
        for json in broken {
            #expect(ActivityLayout(reading: json) == .usual)
        }
    }

    @Test("names a slot and its side")
    func names() {
        #expect(ActivitySlot.allCases.map(\.side) == [.left, .left, .right, .right])
        #expect(ActivitySlot.allCases.map(\.name) == ["Left Top", "Left Bottom", "Right Top", "Right Bottom"])
    }
}
