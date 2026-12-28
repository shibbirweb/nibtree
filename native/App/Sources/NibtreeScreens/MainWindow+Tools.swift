import AppKit
import NibtreeKit

/// What the tools of the MCP server ask of this window (`src/lib/mcp/bridge.ts`).
extension MainWindow {
    /// Answers until the window closes, which ends its events.
    func answerTools() {
        let events = client.events(for: windowLabel)
        Task { [weak self] in
            for await event in events {
                self?.answer(event)
            }
        }
    }

    private func answer(_ event: CoreEvent) {
        switch event.name {
        case McpPictureRequest.name:
            if let request = try? event.payload(as: McpPictureRequest.self) {
                sendPicture(for: request)
            }
        case McpOpenFolderRequest.name:
            if let request = try? event.payload(as: McpOpenFolderRequest.self) {
                show(clone: request)
            }
        default:
            tools.hear(event)
        }
    }

    /// Every tool that windows of this build have.
    static var toolList: [McpTool] {
        #if DEBUG
        McpTools.all + TestTools.all
        #else
        McpTools.all
        #endif
    }

    func makeTools() -> McpBridge {
        let window = McpWindow(files: files, texts: texts, dialogs: dialogs)
        window.host = self
        window.menuInputs = { [weak self] in self?.menuInputs ?? MenuInputs() }
        window.has = { [weak self] in self?.commands.has($0) ?? false }
        window.run = { [weak self] in self?.commands.run($0) }
        window.dialogOfApp = { [weak self] in self?.dialogOverIt }
        window.isDark = { [weak self] in
            self?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        }
        window.isFirst = { [weak self] in self?.isFirstWindow() ?? false }
        return McpBridge(window: window, tools: Self.toolList)
    }

    /// What lies over the window besides its questions.
    private var dialogOverIt: McpWindow.Dialog? {
        if let sheet = attachedSheet {
            return McpWindow.Dialog(kind: "question:file", title: (sheet as? NSSavePanel)?.message ?? sheet.title)
        }
        if chrome.isShortcutsOpen {
            return McpWindow.Dialog(kind: "keyboardShortcuts", title: "Keyboard Shortcuts") { [chrome] in
                chrome.isShortcutsOpen = false
            }
        }
        if let popup = popups.current {
            return McpWindow.Dialog(kind: popup.kind, title: popup.title, details: popup.details) { [popups] in
                popups.close()
            }
        }
        if bar.isOpen {
            return McpWindow.Dialog(kind: "navigationBar", title: "Navigation Bar", details: bar.details) { [bar] in
                bar.close(returningKeyboard: true)
            }
        }
        guard chrome.contextMenu != nil || chrome.openMenu != nil else {
            return nil
        }
        return McpWindow.Dialog(kind: "menu", title: nil) { [chrome] in
            (chrome.contextMenu, chrome.openMenu) = (nil, nil)
        }
    }

    /// Always answers: the tool waits for it. Also a window in the Dock or behind others is drawn.
    private func sendPicture(for request: McpPictureRequest) {
        let picture = Result { try WindowPicture.png(WindowPicture.draw(self)) }
        Task { [client] in
            // Without the core nobody waits anymore.
            switch picture {
            case .success(let png):
                try? await client.mcpAnswerPicture(requestId: request.requestId, png: png)
            case .failure(let error):
                try? await client.mcpRefusePicture(requestId: request.requestId, message: "\(error)")
            }
        }
    }

    /// A tool cloned a repository.
    private func show(clone request: McpOpenFolderRequest) {
        guard !request.folderPath.isEmpty else {
            return
        }
        if request.mode == .workspace {
            Task { [store] in
                await store.addFolder(folderPath: request.folderPath)
            }
        } else {
            open(folderPath: request.folderPath)
        }
    }
}
