import Testing

@testable import NibtreeKit

/// `src/lib/editor/featurePlan.test.ts`. Which features changed between two settings is not asked here: an editor gets
/// all of them as one value, and does nothing for one that is the same.
@Suite("Features of an editor")
struct FeaturePlanTests {
    private func features(_ change: (inout Preferences) -> Void = { _ in }) -> EditorFeatures {
        var preferences = Preferences()
        change(&preferences)
        return EditorFeatures(preferences)
    }

    @Test("all but the margin line and the minimap are on at first")
    func defaults() {
        #expect(features().on == Set(EditorFeature.allCases).subtracting([.ruler, .minimap]))
        #expect(features().rulerColumn == 0)
        #expect(features().completesOnTyping)
    }

    @Test("what moves lines or helps to type is the file editor's only", arguments: [
        EditorFeature.stickyScroll, .minimap, .autoCloseBrackets, .completion, .foldGutter, .scrollPastEnd,
    ])
    func fileOnly(feature: EditorFeature) {
        let all = features { $0[Preferences.editorMinimap] = true }
        #expect(all.applies(feature, in: .file))
        #expect(!all.applies(feature, in: .diff))
        #expect(!all.applies(feature, in: .merge))
    }

    @Test("what draws or selects is everywhere", arguments: [
        EditorFeature.bracketPairColors, .matchBrackets, .indentGuides, .highlightWord, .columnSelection, .ruler,
    ])
    func everywhere(feature: EditorFeature) {
        let all = features { $0[Preferences.editorRulerColumn] = 120 }
        #expect(EditorKind.allCases.allSatisfy { all.applies(feature, in: $0) })
    }

    @Test("the margin line needs a column, and what is off is off everywhere")
    func off() {
        #expect(!features().applies(.ruler, in: .file))
        let less = features {
            $0[Preferences.editorIndentGuides] = false
            $0[Preferences.editorCompletion] = false
        }
        #expect(!less.applies(.indentGuides, in: .file))
        #expect(!less.applies(.completion, in: .file))
        #expect(less.applies(.foldGutter, in: .file))
    }
}
