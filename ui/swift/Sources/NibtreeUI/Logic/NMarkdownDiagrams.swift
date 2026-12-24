import Foundation

/// The app's drawing of mermaid diagrams, for every `NMarkdownPreview`: ui/web's `configureDiagrams`. Nothing in macOS
/// draws them, so the app sets one drawer once, such as mermaid in a hidden web view; without it a diagram shows its
/// source. One is drawn at a time, and the last few are kept.
@MainActor
public enum NMarkdownDiagrams {
    /// Returns a diagram's source as SVG, in dark colors or light ones, or throws why it cannot.
    public typealias Draw = @MainActor (_ source: String, _ isDark: Bool) async throws -> String

    private struct Key: Hashable {
        let source: String
        let isDark: Bool
    }

    private static let limit = 24
    private static var draw: Draw?
    private static var kept: [Key: NMarkdownMedia.Diagram] = [:]
    /// The keys of `kept`, the oldest first.
    private static var order: [Key] = []
    private static var last: Task<Void, Never>?

    /// `draw` draws every diagram from now on; nil stops drawing them.
    public static func configure(_ draw: Draw?) {
        self.draw = draw
        kept = [:]
        order = []
    }

    static var isReady: Bool { draw != nil }

    static func diagram(_ source: String, isDark: Bool) async -> NMarkdownMedia.Diagram {
        let key = Key(source: source, isDark: isDark)
        if let known = kept[key] {
            return known
        }
        let before = last
        let task = Task {
            await before?.value
            if kept[key] == nil {
                keep(await drawn(key), key)
            }
        }
        last = task
        await task.value
        return kept[key] ?? .failed("Diagram closed")
    }

    private static func drawn(_ key: Key) async -> NMarkdownMedia.Diagram {
        guard let draw else {
            return .failed("Diagram closed")
        }
        do {
            let image = NCanvasImage(Data(try await draw(key.source, key.isDark).utf8))
            return image.natural == nil ? .failed("The diagram could not be read") : .drawn(image)
        } catch {
            return .failed(NMarkdownMediaLoader.reason(error) ?? "The diagram could not be drawn")
        }
    }

    private static func keep(_ diagram: NMarkdownMedia.Diagram, _ key: Key) {
        kept[key] = diagram
        order.append(key)
        if order.count > limit {
            kept[order.removeFirst()] = nil
        }
    }
}
