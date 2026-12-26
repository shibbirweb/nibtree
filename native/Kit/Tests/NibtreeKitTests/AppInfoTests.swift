import Testing

@testable import NibtreeKit

@Suite("App info")
struct AppInfoTests {
    @Test("reads the version from an info dictionary")
    func readsVersion() {
        let infoDictionary: [String: Any] = ["CFBundleShortVersionString": "1.2.3-beta.4"]
        #expect(AppInfo.version(in: infoDictionary) == "1.2.3-beta.4")
    }

    @Test("falls back to 0.0.0 without a version")
    func fallsBack() {
        let wrongType: [String: Any] = ["CFBundleShortVersionString": 12]
        #expect(AppInfo.version(in: nil) == "0.0.0")
        #expect(AppInfo.version(in: [:]) == "0.0.0")
        #expect(AppInfo.version(in: wrongType) == "0.0.0")
    }

    @Test("keeps its settings apart from the current app's")
    func ownSettingsFolder() {
        #expect(AppInfo.settingsFolderName == ".nibtree-native")
    }
}
