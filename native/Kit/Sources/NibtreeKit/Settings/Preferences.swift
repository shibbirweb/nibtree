/// What `settings.json` holds: every key with a value that fits, and the keys this version does not know, which a save
/// gives back (`Preferences` in `src/lib/stores/settingsData.ts`). The keys are in the extensions, by section.
public struct Preferences: Equatable, Sendable {
    /// A value for every key.
    private var values: [String: JSONValue]
    private(set) var unknown: [String: JSONValue]

    /// The defaults.
    public init() {
        self.init(reading: nil)
    }

    /// The preferences in a file; nil when there is none yet.
    init(reading file: JSONValue?) {
        let data = file?.fields ?? [:]
        values = Dictionary(uniqueKeysWithValues: Self.all.map { ($0.name, $0.checked(data[$0.name])) })
        let known = values
        // The current app once kept both files in one place.
        unknown = data.filter { known[$0.key] == nil && !WindowState.keys.contains($0.key) }
    }

    /// A value that does not fit is set as it would be read from the file.
    public subscript<Value: Sendable>(key: PreferenceKey<Value>) -> Value {
        get { key.value(of: values[key.name]) }
        set { values[key.name] = key.checked(key.write(newValue)) }
    }

    /// The whole file.
    var json: [String: JSONValue] {
        unknown.merging(values) { _, known in known }
    }

    /// The keys that are not at their default.
    public var changedKeys: Set<String> {
        let usual = Preferences().values
        return Set(values.keys.filter { values[$0] != usual[$0] })
    }

    static let all: [any PreferenceEntry] =
        appearanceKeys + editorKeys + filesKeys + gitKeys + terminalKeys + toolsKeys
    static let names = Set(all.map(\.name))
}

public enum ThemeSetting: String, SettingWord {
    case system, light, dark
}

/// Icons by file type in lists of files.
public enum FileIconMode: String, SettingWord {
    case off, minimal, material
}

/// Where a file's toolbar shows.
public enum FileToolbarPlacement: String, SettingWord {
    case top, bottom, none
}

/// Settings > Appearance.
extension Preferences {
    public static let theme = PreferenceKey<ThemeSetting>("theme", .system)
    /// The id of the color theme in light and in dark.
    public static let lightColorTheme = PreferenceKey("lightColorTheme", ColorTheme.usualLight) {
        ColorTheme.pick($0.text, dark: false)
    }
    public static let darkColorTheme = PreferenceKey("darkColorTheme", ColorTheme.usualDark) {
        ColorTheme.pick($0.text, dark: true)
    }
    public static let uiFontSize = PreferenceKey<Double>("uiFontSize", 13, in: 11...16)
    public static let fileIcons = PreferenceKey<FileIconMode>("fileIcons", .off)
    public static let roundedPanels = PreferenceKey("roundedPanels", true)
    /// The project's color at the left of the header.
    public static let projectColorHeader = PreferenceKey("projectColorHeader", true)
    public static let fileToolbar = PreferenceKey<FileToolbarPlacement>("fileToolbar", .top)
    public static let fileToolbarBreadcrumbs = PreferenceKey("fileToolbarBreadcrumbs", true)
    public static let fileToolbarBadges = PreferenceKey("fileToolbarBadges", true)
    public static let fileToolbarChanges = PreferenceKey("fileToolbarChanges", true)
    public static let fileToolbarBlame = PreferenceKey("fileToolbarBlame", true)
    public static let fileToolbarCopyPath = PreferenceKey("fileToolbarCopyPath", true)
    public static let fileToolbarMarkdownView = PreferenceKey("fileToolbarMarkdownView", true)
    public static let fileToolbarMarkdownFormat = PreferenceKey("fileToolbarMarkdownFormat", true)

    static let appearanceKeys: [any PreferenceEntry] = [
        theme, lightColorTheme, darkColorTheme, uiFontSize, fileIcons, roundedPanels, projectColorHeader, fileToolbar,
        fileToolbarBreadcrumbs, fileToolbarBadges, fileToolbarChanges, fileToolbarBlame, fileToolbarCopyPath,
        fileToolbarMarkdownView, fileToolbarMarkdownFormat,
    ]
}
