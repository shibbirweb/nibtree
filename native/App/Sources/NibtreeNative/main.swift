import AppKit
import NibtreeKit
import NibtreeScreens
import NibtreeUI

// Before anything else: git may have started this program only to ask for a password.
if let exitCode = Core.prepare() {
    exit(exitCode)
}

// AppKit is started by hand, not by a SwiftUI App: the core has to run before it.
NTypography.matchWebTextRendering()

if CommandLine.arguments.contains("--check") {
    exit(StartCheck.run())
}

let application = NSApplication.shared
let pictures = Pictures.asked()
let appDelegate = AppDelegate()
if let pictures {
    application.delegate = pictures
} else {
    application.delegate = appDelegate
}
application.setActivationPolicy(.regular)
application.run()
