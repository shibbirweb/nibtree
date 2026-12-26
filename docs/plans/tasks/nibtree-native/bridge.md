# The bridge between Swift and the Rust core

Read at `1cc0235e` on 2026-12-25. Parts 2 and 3 build it; every later part only calls it.

## What src-tauri already gives us

- The browser version (GM-170) split the core from Tauri. With `default-features = false`, `nibtree_lib` has no Tauri
  in it: `src-tauri/Cargo.toml` (feature `desktop`), used by `src-tauri/browser`.
- All 228 commands are in one list, `src-tauri/src/command_list.rs`. `#[crate::command]` (`src-tauri/macros`) makes two
  entries for each: the Tauri one, and one that takes a name and JSON arguments (`nibtree_lib::browser_command`).
- `src-tauri/src/host/mod.rs` is what a command needs from its program: `Bus` (state, `emit` to all, one or all but
  one window, `exit`), `HostWindow` (a label), `HostChannel` (a stream of JSON or raw bytes), `RawBody` (an editor's
  text as bytes). `src-tauri/src/browser.rs` is a complete example of 120 lines: `prepare`, `Runtime::start`,
  `Runtime::call`, `Runtime::release_tab`.
- So plain functions: status, diffs, branches, log, merge, files, search, terminal, settings, GitHub and the rest.

## What needs Tauri itself, and who does it in the native app

- **Commands marked `desktop`: `window_open`, `window_close`, `window_set_workspace`, `window_focus_owner`**. Today:
  `commands/window.rs`, `commands/window/desktop.rs`. Native: AppKit windows in Swift; the bookkeeping in `windows.rs`
  is plain and gets thin native calls (part 7).
- **`clear_cache` (also `desktop`)**. Today: `commands/config.rs`. Native: Not needed: it restarts the web view's
  process.
- **Events (11): `config-changed`, `repo-changed`, `workspace-changed`, `open-files-changed`, `git-progress`,
  `git-command`, `mcp-ui-request`, `mcp-open-folder`, `mcp-activity`, `askpass-request`, `askpass-done`**. Today:
  `Bus::emit`; heard in `src/lib/api.ts`. Native: The same `Bus`, handed to Swift through one callback.
- **Streams: terminal output, script runs, search results**. Today: `HostChannel`. Native: One callback with a channel
  number, JSON or raw bytes.
- **Open and save dialogs, Reveal in Finder, open a link**. Today: Tauri plugins, called from `src/`. Native:
  `NSOpenPanel`, `NSSavePanel`, `NSWorkspace`.
- **Menu bar**. Today: `src/lib/menu/appMenu.svelte.ts`. Native: `NSMenu` from the same menu data (part 9).
- **Dropped files**. Today: `getCurrentWebview().onDragDropEvent`. Native: AppKit drag and drop.
- **Previews: the `gmpreview` scheme**. Today: `preview_scheme.rs`: `respond` is plain, `http_response` is Tauri's.
  Native: A native call around `respond` (part 56).
- **MCP window and screenshot**. Today: `mcp/host.rs`: trait `Host`. Native: A native `Host` (part 61).
- **Askpass and `cli` start the app's own program again**. Today: `askpass::client_main`, `mcp::cli::run` in `lib.rs`.
  Native: `main.swift` asks the core first (`nibtree_prepare`).

## The choices

- **A. A small C interface over the `host` layer**: a static library, calls by command name, JSON in and out, raw
  bytes for text and streams. For: All 228 commands at once. The same path the browser version already uses and tests.
  No new tool. One new crate, a few additions in `src-tauri`. Against: Swift types are written by hand; JSON costs
  time on large replies.
- **B. UniFFI (typed bindings made by a tool)**. For: Swift types are generated. Against: Every command and type in
  `src-tauri` must be marked for it: a large change to code Windows and Linux ship. A second tool in every build.
- **C. swift-bridge**. For: Typed, no separate interface file. Against: The same large change as B, and async and
  streams need work by hand.
- **D. Run `nibtree-browser` as a helper program and talk over its socket**. For: No Rust work at all. Against: A
  second process to start, watch and end, a port and a token, more memory, terminal bytes through a socket.
- **E. The first try's way: include `src-tauri` files by path in a second crate**. For: None left. Against: Two copies
  of the glue drifted apart; the `host` layer did not exist then.

**Recommendation: A.** It is the smallest change to shared code and it is already proven by the browser version. The two
drawbacks are handled: part 3 decodes a real reply of every command it types, on Linux and macOS, so a changed field
fails CI, and part 65 times the large replies. Only a measured slow one gets a raw-bytes reply of its own.

## Shape

```mermaid
flowchart LR
  S["Screens (native/App)"] --> K["Stores (native/Kit)"]
  K --> C["CoreClient (native/Kit)"]
  C -->|"command, JSON, bytes"| F["C interface (src-tauri/native)"]
  F --> R["nibtree_lib without desktop"]
  R -->|"events, streams, replies"| F
  F -->|"callbacks"| C
```

The C interface, `native/Kit/Sources/CNibtree/include/nibtree.h`:

- `nibtree_prepare()`: First thing in `main`: answers an askpass or `cli` start and returns its exit code, or -1 to go
  on
- `nibtree_start(hooks, context)`: Picks `~/.nibtree-native`, makes the state and keeps the three callbacks: reply,
  event, stream
- `nibtree_call(call_id, window, command, args, raw)`: Runs a command; the reply callback gets the `call_id`, ok or
  error, and JSON
- `nibtree_release_window(window)`: A window closed: its watchers, terminals and searches end
- `nibtree_shutdown()`: Ends every terminal, the MCP server and the memory log, returns the mergetool exit code

As built in part 2 (the header explains each one):

- Bytes and text cross as `nibtree_bytes { data, length }`. An event says which windows it is for: all, one, or all but
  one, with that window's label.
- Calls start in the order they are made. A short command (a key sent to a terminal) ends before the next one starts.
- Every `call_id` gets one reply. A call before `nibtree_start` gets its error once the core starts.
- The merge tool's Save and Cancel send the event `exit-requested` `{ code }`; Swift closes its windows and ends.
- After `nibtree_shutdown` no event or stream message starts; commands that still run may reply.
- `native/scripts/core.sh` builds the library and prints the flags every `swift build` and `swift test` needs.

As built in part 3 (`native/Kit/Sources/NibtreeKit/`):

- `Core/CoreClient.swift`: `call`, `callRaw`, `stream`, `events(for:)`, `releaseWindow`, `shutdown`. `RustCore` is the
  one file that calls the C functions, behind the protocol `CoreTransport`, so tests can play the core.
- A new command is a typed function in `Commands/CoreClient+<Area>.swift`, named as in `src/lib/api.ts`, and its types
  go into `Types/`. A set of words that may grow is an enum that conforms to `CoreWord`, with `unknown(String)`.
- Each new command gets a `ReplyCheck` test on the messy demo: it fails on a field Swift lacks.
- Cancelling a task drops the reply and throws at once; the command itself goes on in Rust.

As built in part 7 (`src-tauri/src/native/windows.rs`):

- Commands whose name begins with `native_window` are the native app's own: the bridge answers them, and they are in no
  shared list. They keep the window book (`windows.rs`): restore, open, owner, shown, moved, focused, closed, quit.
- `native_window_closed` comes before `nibtree_release_window`. After `native_window_quit` nothing changes the saved
  windows.

As built in part 61 (`src-tauri/src/native/mcp.rs`):

- `native_mcp_picture` is the third kind of call that only the bridge answers: a window's answer to the event
  `mcp-picture-request`, with the PNG as raw bytes. A tool waits at most 10 seconds for it, on the server's thread.
- `nibtree_shutdown` lets a tool that waits for a picture go before it ends the server.

Rules: callbacks arrive on Rust threads and their bytes are valid only during the call, so `RustCore` copies them.
Replies are read off the main actor; a store on the main actor awaits them. Events and streams keep their order. No
Rust panic may cross the interface.

## Two Swift packages

- `native/Kit` (`NibtreeKit`): client, types, stores and rules. No SwiftUI or AppKit, so it also compiles and tests on
  Linux, where runners are plentiful, with the real core linked in.
- `native/App`: `NibtreeScreens` (views made of `ui/swift` components) and `NibtreeNative` (the program). macOS only.
