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
            break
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
