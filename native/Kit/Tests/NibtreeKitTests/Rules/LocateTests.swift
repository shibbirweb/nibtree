import Testing

@testable import NibtreeKit

/// The cases of `locate.test.ts`.
@Suite("Folders to open for a file")
struct LocateTests {
    @Test("the workspace folder and every folder down to the file")
    func folders() {
        let deep = FoldersToOpen.folders(from: "/work/shop", to: "/work/shop/src/cart/total.ts")
        #expect(deep == ["/work/shop", "/work/shop/src", "/work/shop/src/cart"])
        #expect(FoldersToOpen.folders(from: "/work/shop", to: "/work/shop/README.md") == ["/work/shop"])
        let other = FoldersToOpen.folders(from: "/w é", to: "/w é/文件夹/子 文件夹/a")
        #expect(other == ["/w é", "/w é/文件夹", "/w é/文件夹/子 文件夹"])
    }

    @Test("none for the folder itself and for files outside of it", arguments: [
        "/work/shop", "/work/shopping/a.ts", "/elsewhere/a.ts",
    ])
    func outside(filePath: String) {
        #expect(FoldersToOpen.folders(from: "/work/shop", to: filePath).isEmpty)
    }

    @Test("a workspace folder at the top of the disk")
    func top() {
        #expect(FoldersToOpen.folders(from: "/", to: "/etc/hosts") == ["/", "/etc"])
    }
}

/// The cases of `reveal.test.ts`.
@Suite("Words and targets of the Files panel's menu")
struct RevealTests {
    @Test("the file manager of each system")
    func labels() {
        #expect(RevealWords.label(platform: "macOS") == "Reveal in Finder")
        #expect(RevealWords.label(platform: "Windows") == "Reveal in File Explorer")
        #expect(RevealWords.label(platform: "Linux") == "Open Containing Folder")
        #expect(RevealWords.label(platform: "Unknown") == "Reveal in Finder")
    }

    @Test("a terminal opens in the folder itself, or in the one that holds the file")
    func terminal() {
        #expect(RevealWords.terminalFolder(for: "/work/app/src", isDir: true) == "/work/app/src")
        #expect(RevealWords.terminalFolder(for: "/work/app/src/main.ts", isDir: false) == "/work/app/src")
        #expect(RevealWords.terminalFolder(for: "/top.txt", isDir: false) == "/")
    }
}
