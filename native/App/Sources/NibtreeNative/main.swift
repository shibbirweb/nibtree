import AppKit
import NibtreeKit
import NibtreeScreens
import NibtreeUI

// AppKit is started by hand, not by a SwiftUI App: the core has to run before it.
NTypography.matchWebTextRendering()

if CommandLine.arguments.contains("--check") {
    exit(StartCheck.run())
}

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.delegate = appDelegate
application.setActivationPolicy(.regular)
application.run()
