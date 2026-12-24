import AppKit
import NibtreeKit
import NibtreeScreens

/// `--check`: makes the main window without showing it and answers `ok`, so CI knows that the built app starts.
@MainActor
enum StartCheck {
    /// The program's exit code.
    static func run() -> Int32 {
        _ = NSApplication.shared
        let window = MainWindow(named: AppInfo.name)
        window.layoutIfNeeded()
        guard let content = window.contentView, content.frame.width > 0, content.frame.height > 0 else {
            FileHandle.standardError.write(Data("The main window has no content\n".utf8))
            return 1
        }
        print("ok")
        return 0
    }
}
