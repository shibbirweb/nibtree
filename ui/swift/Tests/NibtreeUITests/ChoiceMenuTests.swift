import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// ChoiceMenu.svelte's arrow keys, its head and rows, and where a click lands.
@Suite("ChoiceMenu")
@MainActor
struct ChoiceMenuTests {
    private func look(status: String = "On", labels: [String] = ["Off", "Always"]) -> NChoiceMenuLook {
        NChoiceMenuLook(
            title: "Keep Awake", status: status, labels: labels,
            descriptions: labels.indices.map { $0 == 0 ? "Sleep as usual." : nil }, chosen: 1)
    }

    @Test("the arrows go around the ends; with none lit, Down starts at the first and Up at the last")
    func arrows() {
        #expect(NChoiceMenuLook.step(from: 0, down: true, count: 3) == 1)
        #expect(NChoiceMenuLook.step(from: 2, down: true, count: 3) == 0)
        #expect(NChoiceMenuLook.step(from: 0, down: false, count: 3) == 2)
        #expect(NChoiceMenuLook.step(from: nil, down: true, count: 3) == 0)
        #expect(NChoiceMenuLook.step(from: nil, down: false, count: 3) == 2)
        #expect(NChoiceMenuLook.step(from: 1, down: true, count: 0) == nil)
    }

    @Test("a choice list that got shorter keeps the arrows inside it")
    func shorter() {
        #expect(NChoiceMenuLook.step(from: 5, down: false, count: 2) == 0)
        #expect(NChoiceMenuLook.step(from: 5, down: true, count: 2) == 0)
    }

    @Test("the title and the status shrink in proportion, but never under their longest word")
    func shrink() {
        let fits = NChoiceMenuLook.shrink((60, 20), least: (30, 20), room: 100)
        #expect(fits.0 == 60 && fits.1 == 20)
        let both = NChoiceMenuLook.shrink((150, 50), least: (30, 20), room: 100)
        #expect(both.0 == 75 && both.1 == 25)
        let title = NChoiceMenuLook.shrink((150, 50), least: (90, 5), room: 100)
        #expect(title.0 == 90 && title.1 == 10)
        let status = NChoiceMenuLook.shrink((150, 50), least: (30, 40), room: 100)
        #expect(status.0 == 60 && status.1 == 40)
    }

    @Test("the rows follow the head and the separator; a description adds its line and the gap")
    func rows() {
        let look = look()
        let measure = look.measure(width: 240)
        let space = GMChoiceMenuTokens.separatorSpace
        let padding = 2 * GMChoiceMenuTokens.itemPaddingY
        let label = look.labels[0].line.height
        let note = look.descriptions[0]?.line.height ?? 0
        #expect(measure.separator == padding + look.title.line.height + space)
        #expect(measure.rows.count == 2)
        #expect(measure.rows[0].minY == measure.separator + 1 + space)
        #expect(measure.rows[0].height == padding + label + GMChoiceMenuTokens.linesGap + note)
        #expect(measure.rows[1].height == padding + label)
        #expect(measure.height == measure.rows[1].maxY)
    }

    @Test("the status ends at the head's padding; an empty one draws nothing")
    func status() {
        let look = look()
        let measure = look.measure(width: 240)
        let end = measure.words[1].spot.x + measure.words[1].layout.width
        #expect(abs(end - (240 - GMChoiceMenuTokens.itemPaddingX)) < 0.01)
        #expect(measure.words.count == 5)
        #expect(self.look(status: "").measure(width: 240).words.count == 4)
    }

    @Test("without choices the menu is its head and the separator with its space")
    func empty() {
        let measure = look(labels: []).measure(width: 240)
        #expect(measure.rows.isEmpty)
        #expect(measure.height == measure.separator + 1 + GMChoiceMenuTokens.separatorSpace)
    }

    @Test("a click picks the row under it; the head picks none")
    func hit() {
        let look = look()
        look.placed.measure = look.measure(width: 240)
        let second = look.placed.measure.rows[1]
        #expect(look.placed.index(at: CGPoint(x: 20, y: 4)) == nil)
        #expect(look.placed.index(at: CGPoint(x: 20, y: second.midY)) == 1)
        #expect(look.placed.index(at: CGPoint(x: -2, y: second.midY)) == nil)
    }
}
