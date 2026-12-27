import NibtreeCode
import Testing

/// `src/lib/editor/minimapModel.test.ts`.
@Suite("Minimap")
struct MinimapModelTests {
    private func layout(_ lineCount: Int, top: Double, visible: Double) -> NCodeMap.Layout {
        NCodeMap.Layout(lineCount: lineCount, top: top, visible: visible, height: 600)
    }

    @Test("draws a short text whole from the top")
    func short() {
        let layout = layout(100, top: 20, visible: 40)
        #expect(layout.firstLine == 0)
        #expect(layout.lineCount == 100)
        #expect(layout.offset == 0)
        #expect(layout.sliderTop == 40)
        #expect(layout.sliderHeight == 80)
    }

    @Test("scrolls a long text so that its ends meet the minimap's ends")
    func long() {
        let top = layout(20_000, top: 0, visible: 50)
        #expect(top.firstLine == 0)
        #expect(top.sliderTop == 0)
        #expect(top.lineCount == 301)
        let end = layout(20_000, top: 19_950, visible: 50)
        #expect(abs(end.sliderTop + end.sliderHeight - 600) < 0.01)
        #expect(end.firstLine == 19_700)
        let middle = layout(20_000, top: 9_975, visible: 50)
        #expect(abs(middle.sliderTop - (600 - middle.sliderHeight) / 2) < 0.01)
    }

    @Test("finds the line under a click and puts it in the middle")
    func click() {
        let layout = layout(100, top: 0, visible: 20)
        #expect(layout.line(at: 51, lineCount: 100) == 25)
        #expect(layout.line(at: 5000, lineCount: 100) == 99)
        #expect(layout.top(forClickAt: 100, lineCount: 100, visible: 20) == 40)
        #expect(layout.top(forClickAt: 2, lineCount: 100, visible: 20) == 0)
        #expect(layout.top(forClickAt: 199, lineCount: 100, visible: 20) == 80)
    }

    @Test("moves the slider with the pointer")
    func drag() {
        let top = { (start: Double, distance: Double, lineCount: Int, visible: Double) in
            NCodeMap.top(from: start, draggedBy: distance, lineCount: lineCount, visible: visible, height: 600)
        }
        #expect(abs(top(10, 4, 100, 20) - 12) < 0.01)
        // In a long text the slider's way is the height of the minimap.
        #expect(abs(top(0, 500, 20_000, 50) - 19_950) < 0.01)
        #expect(top(0, -10, 20_000, 50) == 0)
        #expect(top(0, 10, 10, 50) == 0)
    }

    private func runs(_ text: String, _ tones: [NCodeInk.Tone?] = [], columns: Int = 100) -> [NCodeMap.Run] {
        let units = Array(text.utf16)
        let all = tones + Array(repeating: nil, count: units.count - tones.count)
        return NCodeMap.runs(units[...], tones: all[...], tabSize: 4, columns: columns)
    }

    @Test("joins letters of one color and leaves spaces out")
    func pieces() {
        #expect(
            runs("const a = 1", Array(repeating: .keyword, count: 5)) == [
                NCodeMap.Run(column: 0, length: 5, tone: .keyword), NCodeMap.Run(column: 6, length: 1, tone: .plain),
                NCodeMap.Run(column: 8, length: 1, tone: .plain), NCodeMap.Run(column: 10, length: 1, tone: .plain),
            ])
        #expect(runs("\tab") == [NCodeMap.Run(column: 4, length: 2, tone: .plain)])
        #expect(runs("abcdef", columns: 3) == [NCodeMap.Run(column: 0, length: 3, tone: .plain)])
    }

    @Test("paints a margin around what shows, and moves the picture in it")
    func painted() {
        let layout = layout(20_000, top: 10_000, visible: 50)
        let painted = NCodeMap.Painted(layout, lineCount: 20_000)
        #expect(painted.firstLine == layout.firstLine - 100)
        #expect(painted.lineCount == layout.lineCount + 200)
        #expect(painted.covers(layout))
        #expect(abs(painted.shift(layout) - 200 - layout.offset) < 0.01)
        // A little scrolling stays inside; a long jump needs another picture.
        #expect(painted.covers(self.layout(20_000, top: 10_100, visible: 50)))
        #expect(!painted.covers(self.layout(20_000, top: 15_000, visible: 50)))
    }

    @Test("the picture stays in the text")
    func ends() {
        let painted = NCodeMap.Painted(layout(80, top: 0, visible: 50), lineCount: 80)
        #expect(painted.firstLine == 0)
        #expect(painted.lineCount == 80)
    }
}
