// Windows in many states, for nativeCases.test.ts: what the menu bar's state is worked out from. Every input is given,
// so the native app reads the same ones.
import type { GitFileInputs, GitRepoInputs, MenuInputs } from "./menuState";

const repo: GitRepoInputs = {
  busy: false,
  ahead: 0,
  behind: 0,
  branch: "main",
  unborn: false,
  op: "none",
  conflicts: 0,
  changes: 2,
  remotes: 1,
  github: false,
  bisecting: false,
  remoteLinks: 0,
};

const gitFile: GitFileInputs = {
  busy: false,
  changed: true,
  untracked: false,
  unstaged: true,
  conflicted: false,
  hasEditor: true,
};

const usual: Required<MenuInputs> = {
  mode: "app",
  workspace: { folderCount: 1 },
  repo,
  gitFile: null,
  blameGutter: false,
  shownView: "none",
  activeFile: null,
  dirtyCount: 0,
  tabCount: 0,
  closedTabCount: 0,
  activeTabPinned: false,
  logShown: false,
  editorGroups: { enabled: true, count: 1, focusedIndex: 0, canSplit: false },
  leftPanel: null,
  shownPanels: [],
  explorerOpen: false,
  aiPanelOpen: false,
  leftBarVisible: false,
  rightBarVisible: false,
  terminalOpen: false,
  gitConsoleOpen: false,
  gitConsoleEnabled: true,
  theme: "system",
  wordWrap: false,
  stickyScroll: false,
  minimap: false,
  fileIcons: "off",
  detectIndentation: false,
  doNotDisturb: false,
  notificationsOpen: false,
  diffLines: null,
  editor: { focused: false, inText: false, writable: false },
  hasRecent: true,
};

const typing = { focused: true, inText: true, writable: true };
const file = { dirty: false, editable: true, markdownMode: null, untitled: false };

export interface MenuCase {
  what: string;
  inputs: Required<MenuInputs>;
}

function window(what: string, inputs: Partial<MenuInputs>): MenuCase {
  return { what, inputs: { ...usual, ...inputs } };
}

function repository(what: string, changes: Partial<GitRepoInputs>): MenuCase {
  return window(what, { repo: { ...repo, ...changes } });
}

/** The first is the one the others are compared with. */
export const WINDOW_CASES: MenuCase[] = [
  window("a folder with changes", {}),
  window("nothing open", { workspace: null, repo: null, hasRecent: false }),
  window("a folder without a repository", { repo: null, activeFile: file, shownView: "file", tabCount: 1 }),
  window("typing in a changed file", {
    gitFile,
    shownView: "file",
    activeFile: { ...file, dirty: true },
    dirtyCount: 2,
    tabCount: 3,
    closedTabCount: 1,
    activeTabPinned: true,
    blameGutter: true,
    editorGroups: { enabled: true, count: 1, focusedIndex: 0, canSplit: true },
    editor: typing,
  }),
  window("reading a file that cannot be changed", {
    gitFile: { ...gitFile, changed: false, unstaged: false, hasEditor: false },
    shownView: "file",
    activeFile: { ...file, editable: false },
    tabCount: 1,
    editor: { ...typing, writable: false },
  }),
  window("an untitled tab, and the keyboard in the find bar", {
    shownView: "file",
    activeFile: { ...file, dirty: true, untitled: true },
    dirtyCount: 1,
    tabCount: 1,
    editor: { focused: true, inText: false, writable: false },
  }),
  window("a file git does not know", {
    gitFile: { ...gitFile, untracked: true },
    shownView: "file",
    activeFile: file,
    tabCount: 1,
  }),
  window("a file with conflicts", {
    gitFile: { ...gitFile, conflicted: true },
    shownView: "file",
    activeFile: file,
    tabCount: 1,
  }),
  window("a diff of unstaged lines", { shownView: "diff", diffLines: "unstaged" }),
  window("a diff of staged lines", { shownView: "diff", diffLines: "staged" }),
  window("three folders, every panel and two groups", {
    workspace: { folderCount: 3 },
    shownView: "file",
    activeFile: { ...file, markdownMode: "split" },
    tabCount: 2,
    logShown: true,
    editorGroups: { enabled: true, count: 2, focusedIndex: 1, canSplit: true },
    leftPanel: "branches",
    shownPanels: ["branches", "files", "ai", "notifications", "scripts", "changes"],
    explorerOpen: true,
    aiPanelOpen: true,
    notificationsOpen: true,
    leftBarVisible: true,
    rightBarVisible: true,
    terminalOpen: true,
    gitConsoleOpen: true,
    theme: "dark",
    wordWrap: true,
    stickyScroll: true,
    minimap: true,
    fileIcons: "material",
    detectIndentation: true,
    doNotDisturb: true,
  }),
  window("the first of two groups, no split editor, no Git Console", {
    shownView: "file",
    activeFile: { ...file, markdownMode: "preview" },
    tabCount: 2,
    editorGroups: { enabled: false, count: 2, focusedIndex: 0, canSplit: true },
    gitConsoleEnabled: false,
    gitConsoleOpen: true,
    theme: "light",
    fileIcons: "minimal",
  }),
  window("the first of two groups", {
    shownView: "log",
    logShown: true,
    editorGroups: { enabled: true, count: 2, focusedIndex: 0, canSplit: false },
  }),
  window("the merge tool", { mode: "mergeTool", workspace: null, repo: null, editor: typing }),
];

export const GIT_CASES: MenuCase[] = [
  WINDOW_CASES[0],
  window("a git command runs", {
    repo: { ...repo, busy: true, ahead: 2, behind: 1, github: true, remoteLinks: 1, op: "merge", conflicts: 1 },
    gitFile: { ...gitFile, busy: true },
    shownView: "diff",
    diffLines: "unstaged",
  }),
  repository("commits to push and to pull", { ahead: 2, behind: 1 }),
  repository("no changes", { changes: 0 }),
  repository("a rebase with conflicts", { op: "rebase", conflicts: 2, branch: null }),
  repository("a merge without conflicts", { op: "merge" }),
  repository("a cherry-pick", { op: "cherryPick" }),
  repository("a revert", { op: "revert" }),
  repository("another operation", { op: "other" }),
  repository("conflicts of a stash", { conflicts: 1 }),
  repository("no branch", { branch: null, github: true }),
  repository("no commit yet", { unborn: true }),
  repository("no remote", { remotes: 0 }),
  repository("a bisect", { bisecting: true }),
  window("a repository on GitHub", { repo: { ...repo, github: true, remoteLinks: 2 }, gitFile, activeFile: file }),
];
