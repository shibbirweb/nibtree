/// A scene's `openFiles`: tabs of files, by their paths in the demo.
public struct SceneFiles: Decodable, Equatable, Sendable {
    /// Each in a tab that stays, in this order.
    public let files: [String]
    /// Pinned then.
    public let pinned: [String]
    /// Opened last with a single click, so in the preview tab, which shows. Without it the last one of `files` does.
    public let preview: String?

    private enum Key: String, CodingKey {
        case files, pinned, preview
    }

    init(files: [String], pinned: [String] = [], preview: String? = nil) {
        self.files = files
        self.pinned = pinned
        self.preview = preview
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        files = try values.decode([String].self, forKey: .files)
        pinned = try values.decodeIfPresent([String].self, forKey: .pinned) ?? []
        preview = try values.decodeIfPresent(String.self, forKey: .preview)
    }
}

extension TabsStore {
    /// Does a scene's `openFiles`. `demo` is the demo's folder.
    public func open(_ scene: SceneFiles, in demo: String) throws {
        for path in scene.files + scene.pinned + [scene.preview].compactMap({ $0 }) {
            guard WorkspacePaths.folder(for: "\(demo)/\(path)", in: workspace.folders) != nil else {
                throw SceneProblem("\"\(path)\" is not in a folder that is open")
            }
        }
        for path in scene.files {
            openFile("\(demo)/\(path)", pin: true)
        }
        for path in scene.pinned {
            setPinned("\(demo)/\(path)", true)
        }
        if let preview = scene.preview {
            openFile("\(demo)/\(preview)")
        }
    }

    /// The names in the strips, to find a scene's `waitFor`.
    public var shownWords: [String] {
        groups.groups.flatMap { group in
            zip(group.tabs, group.labels).map { editors.name($0.path) ?? $1.name }
        }
    }

    /// What it still waits for, in words, or nil.
    public var unfinished: String? { isRestoring ? "opening the tabs of the last session" : nil }
}
