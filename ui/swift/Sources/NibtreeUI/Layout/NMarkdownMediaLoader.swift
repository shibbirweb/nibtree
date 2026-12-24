import Foundation

/// Loads the local images and draws the diagrams of one preview, each once while its page has it.
@MainActor
final class NMarkdownMediaLoader {
    private static let unreadable = "Image not found"

    private(set) var files: [String: NMarkdownMedia.Picture] = [:]
    private(set) var diagrams: [String: NMarkdownMedia.Diagram] = [:]
    /// Something came that the page can show.
    var onload: (() -> Void)?
    private var wantedFiles: Set<String> = []
    private var wantedDiagrams: Set<String> = []
    private var loading: Set<String> = []
    private var drawing: Set<String> = []

    /// The images and the diagrams of the page now. Any other is let go; one shown again is read anew.
    func want(files paths: Set<String>, diagrams sources: Set<String>) {
        (wantedFiles, wantedDiagrams) = (paths, sources)
        files = files.filter { paths.contains($0.key) }
        diagrams = diagrams.filter { sources.contains($0.key) }
    }

    func load(_ filePath: String, with loadImage: @escaping @MainActor (String) async throws -> String) {
        guard loading.insert(filePath).inserted else {
            return
        }
        Task { [weak self] in
            var picture = NMarkdownMedia.Picture.failed(Self.unreadable)
            do {
                let image = NCanvasImage.load(try await loadImage(filePath))
                if image.natural != nil {
                    picture = .shown(image)
                }
            } catch {
                picture = .failed(Self.reason(error) ?? Self.unreadable)
            }
            self?.loaded(filePath, picture)
        }
    }

    private func loaded(_ filePath: String, _ picture: NMarkdownMedia.Picture) {
        loading.remove(filePath)
        if wantedFiles.contains(filePath) {
            files[filePath] = picture
            onload?()
        }
    }

    func draw(_ source: String, isDark: @escaping () -> Bool) {
        guard NMarkdownDiagrams.isReady, drawing.insert(source).inserted else {
            return
        }
        let dark = isDark()
        Task { [weak self] in
            let diagram = await NMarkdownDiagrams.diagram(source, isDark: dark)
            self?.drawn(source, diagram)
            if isDark() != dark {
                // The theme changed meanwhile.
                self?.redraw(isDark: isDark)
            }
        }
    }

    private func drawn(_ source: String, _ diagram: NMarkdownMedia.Diagram) {
        drawing.remove(source)
        if wantedDiagrams.contains(source) {
            diagrams[source] = diagram
            onload?()
        }
    }

    /// Draws the diagrams again in the theme's colors; they stay as they are until then.
    func redraw(isDark: @escaping () -> Bool) {
        for source in diagrams.keys {
            draw(source, isDark: isDark)
        }
    }

    /// What an error says for the reader, or nil when it only has the system's words.
    static func reason(_ error: any Error) -> String? {
        (error as? any LocalizedError)?.errorDescription
    }
}
