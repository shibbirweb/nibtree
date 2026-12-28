import Foundation
import Testing

@testable import NibtreeKit

@Suite("Picture scenes")
struct PictureSceneTests {
    private func scene(_ steps: String) throws -> PictureScene {
        let json = """
            {"demo": "messy", "folder": "", "width": 1400, "height": 880, "steps": [\(steps)],
             "waitFor": "atlas", "missing": ["the log"]}
            """
        return try CoreJSON.decode(PictureScene.self, from: Data(json.utf8))
    }

    @Test("reads every step")
    func steps() throws {
        let scene = try scene(
            """
            {"do": "openFolder", "folder": "apps/web"},
            {"do": "selectFile", "repository": "", "path": "src/a.ts", "area": "staged"},
            {"do": "fold", "group": "clean"}, {"do": "fold", "repository": "apps/api"},
            {"do": "fold", "repository": "apps/api", "group": "unstaged"},
            {"do": "resize", "width": 960, "height": 600},
            {"do": "openFolders", "folders": ["apps", ""]}, {"do": "activate", "repository": "apps/api"},
            {"do": "openMenu", "menu": "repository"}, {"do": "openShortcuts"}, {"do": "pickRepository"},
            {"do": "openWelcomePage", "page": "customize"}, {"do": "searchProjects", "text": "日本"},
            {"do": "clickFile", "path": "apps/web"}, {"do": "addFile", "path": "apps/a.ts"},
            {"do": "openFileMenu", "path": "apps/a.ts", "x": 900, "y": 300},
            {"do": "chooseItem", "label": "Cut"}, {"do": "typeText", "text": "b.ts"},
            {"do": "openFiles", "files": ["a.ts"]},
            {"do": "openFiles", "files": ["a.ts", "é.ts"], "pinned": ["a.ts"], "preview": "c.ts"},
            {"do": "newFile"}, {"do": "editText", "text": "é"}, {"do": "editText", "text": ["a", ""]},
            {"do": "split", "direction": "down"}, {"do": "showCode"},
            {"do": "showCode", "folds": [3], "rows": 9, "marks": [{"from": 1, "to": 2, "kind": "added"}]},
            {"do": "find", "text": "a"}, {"do": "find", "text": "a+", "regex": true, "replacement": ""}
            """)
        #expect(
            scene.steps == [
                .openFolder("apps/web"),
                .selectFile(FileSelection(repoRoot: "", path: "src/a.ts", area: .staged)),
                .fold(.cleanRepositories), .fold(.repository("apps/api")),
                .fold(.group(.unstaged, repository: "apps/api")), .resize(width: 960, height: 600),
                .openFolders(["apps", ""]), .activate("apps/api"), .openMenu(.repository),
                .openShortcuts, .pickRepository, .openWelcomePage(.customize), .searchProjects("日本"),
                .clickFile("apps/web"), .addFile("apps/a.ts"), .openFileMenu("apps/a.ts", x: 900, y: 300),
                .chooseItem("Cut"), .typeText("b.ts"), .openFiles(SceneFiles(files: ["a.ts"])),
                .openFiles(SceneFiles(files: ["a.ts", "é.ts"], pinned: ["a.ts"], preview: "c.ts")),
                .newFile, .editText("é"), .editText("a\n"), .split(.down), .showCode(SceneCode()),
                .showCode(SceneCode(folds: [3], rows: 9, marks: [SceneCode.Mark(from: 1, to: 2, kind: "added")])),
                .find(SceneFind("a")), .find(SceneFind("a+", isPattern: true, replacement: "")),
            ])
        #expect(scene.demo.folderName == "messy demo")
        #expect(scene.folder?.isEmpty == true)
        #expect(scene.missing == ["the log"])
    }

    @Test("reads messages and questions")
    func messages() throws {
        let scene = try scene(
            """
            {"do": "notify", "kind": "error", "title": "Could not push main", "source": "web", "minutesAgo": 2},
            {"do": "confirm", "title": "Discard?", "message": "Gone", "confirmLabel": "Discard", "danger": true},
            {"do": "prompt", "title": "New Tag", "label": "Name", "initial": "v1", "confirmLabel": "Create",
             "secondLabel": "Message", "checkbox": "Push"}
            """)
        guard scene.steps.count == 3, case .notify(let note) = scene.steps[0],
            case .confirm(let confirm) = scene.steps[1], case .prompt(let prompt) = scene.steps[2]
        else {
            Issue.record("Other steps: \(scene.steps)")
            return
        }
        #expect(note.kind == .error)
        #expect(note.source == "web")
        #expect(note.detail == nil)
        #expect(note.minutesAgo == 2)
        #expect(confirm.question.isDanger)
        #expect(confirm.question.confirmLabel == "Discard")
        #expect(prompt.question.draft == PromptAnswer(text: "v1", isChecked: true))
    }

    @Test(
        "refuses a step or a group it does not know",
        arguments: [
            #"{"do": "fly"}"#, #"{"do": "fold", "group": "x"}"#, #"{"do": "openMenu", "menu": "x"}"#, #"{"do": "split"}"#,
        ])
    func unknownWords(step: String) {
        #expect(throws: DecodingError.self) {
            try scene(step)
        }
    }

    @Test("reads a popup, whose text may be left out")
    func popups() throws {
        let steps = #"{"do": "openPopup", "popup": "quickOpen", "text": "a"},"#
            + #"{"do": "openPopup", "popup": "navigationBar"}"#
        #expect(try scene(steps).steps == [.openPopup(.quickOpen, "a"), .openPopup(.navigationBar, "")])
        #expect(throws: DecodingError.self) {
            try scene(#"{"do": "openPopup", "popup": "x"}"#)
        }
    }

    @Test("reads the settings, which a scene may leave out")
    func settings() throws {
        #expect(try scene("").settings == nil)
        let json = #"{"demo":"clean","folder":"","width":1,"height":1,"steps":[],"settings":{"uiFontSize":16},"#
            + #""waitFor":"a","missing":[]}"#
        let scene = try CoreJSON.decode(PictureScene.self, from: Data(json.utf8))
        #expect(scene.settings == ["uiFontSize": .number(16)])
    }

    @Test("a scene without a folder is the welcome screen")
    func welcome() throws {
        let json = #"{"demo":"clean","width":1,"height":1,"steps":[],"waitFor":"a","missing":[]}"#
        #expect(try CoreJSON.decode(PictureScene.self, from: Data(json.utf8)).folder == nil)
    }

    @Test("the right side is closed unless the scene's layout opens it")
    func layout() throws {
        #expect(try scene("").state == ["explorerOpen": .bool(false)])
        let json = #"{"demo":"clean","folder":"","width":1,"height":1,"steps":[],"waitFor":"a","missing":[],"#
            + #""layout":{"explorerOpen":true,"sidebarWidth":900}}"#
        let scene = try CoreJSON.decode(PictureScene.self, from: Data(json.utf8))
        #expect(scene.state == ["explorerOpen": .bool(true), "sidebarWidth": .number(900)])
    }

    @Test("reads the scenes of the repository")
    func files() throws {
        let native = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let folder = native.appendingPathComponent("scenes", isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        #expect(files.count >= 2)
        for file in files {
            let scene = try CoreJSON.decode(PictureScene.self, from: Data(contentsOf: file))
            #expect(!scene.waitFor.isEmpty, "\(file.lastPathComponent)")
        }
    }

    @Test("the arguments: three folders after --pictures, or none of it")
    func arguments() throws {
        #expect(try PictureArguments(["app", "/work"], workingFolder: "/here") == nil)
        let given = try PictureArguments(["app", "--pictures", "scenes", "/demos", "out"], workingFolder: "/here")
        #expect(given?.scenesFolder == "/here/scenes")
        #expect(given?.demosFolder == "/demos")
        #expect(given?.outFolder == "/here/out")
        #expect(throws: SceneProblem.self) {
            try PictureArguments(["app", "--pictures", "scenes"], workingFolder: "/here")
        }
    }
}
