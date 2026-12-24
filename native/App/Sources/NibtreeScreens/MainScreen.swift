import NibtreeUI
import SwiftUI

/// Everything inside a main window.
public struct MainScreen: View {
    public init() {}

    public var body: some View {
        NAppShell(editor: { NEmptyState(title: "Open a folder to start", variant: .area) })
            // The window's title bar is clear and lies over the shell, which draws up to the top edge.
            .ignoresSafeArea()
            .nibtreeTheme()
    }
}
