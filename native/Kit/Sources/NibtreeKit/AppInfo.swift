import Foundation

/// What the app calls itself. It has its own name, id and settings folder, so it runs beside the current app and never
/// touches that one's settings.
public enum AppInfo {
    public static let name = "Nibtree Native"
    public static let bundleId = "io.github.shibbirweb.nibtree-native"
    /// The settings folder's name inside the home folder.
    public static let settingsFolderName = ".nibtree-native"

    /// The version in a bundle's info dictionary, or "0.0.0" without one (a program started outside its app).
    public static func version(in infoDictionary: [String: Any]?) -> String {
        infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }
}
