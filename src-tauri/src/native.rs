//! The app's side of the native macOS app (`nibtree-native`, src-tauri/native): its own settings folder, its
//! launch modes and what ends with it. Commands, events and Channels are the browser version's (browser.rs).

pub mod mcp;
pub mod windows;

use std::sync::atomic::Ordering;
use std::sync::Arc;

use serde_json::json;

use crate::browser::{Events, Runtime};
use crate::host::Target;
use crate::state::LaunchMode;

/// Asks the program to end with `{ code }`: its windows close first, so the core never ends the process.
pub const EXIT_EVENT: &str = "exit-requested";

/// First thing in `main`, with the arguments after the program's name. An exit code when this run was only an
/// answer to git (see askpass.rs) or the command line tool; None when the app goes on.
pub fn prepare(args: &[String]) -> Option<i32> {
    if let Some(code) = crate::askpass::client_main() {
        return Some(code);
    }
    // Before the command line tool, which looks for the running app in this folder.
    nibtree_cli::home::use_dir_name(nibtree_cli::home::NATIVE_DIR_NAME);
    if args.first().map(String::as_str) == Some("cli") {
        return Some(nibtree_cli::run(&args[1..]));
    }
    crate::git::repo::configure_libgit2();
    None
}

/// Starts the app, or the merge tool when `git mergetool` passed its four files.
pub fn start(args: &[String], events: Events) -> Runtime {
    // Again, for a program that skipped `prepare`: it must never write to the desktop app's folder.
    nibtree_cli::home::use_dir_name(nibtree_cli::home::NATIVE_DIR_NAME);
    let exit_events = events.clone();
    let exit = move |code: i32| exit_events(Target::All, EXIT_EVENT, json!({ "code": code }));
    let runtime = Runtime::launch(LaunchMode::from_args(args), events, Box::new(exit));
    runtime.state().mcp.attach_host(Arc::new(mcp::NativeHost::new(runtime.app())));
    runtime
}

/// The app is ending: no terminal, MCP server or memory log stays behind. Returns the program's exit code.
pub fn shutdown(runtime: &Runtime) -> i32 {
    let state = runtime.state();
    state.terminals.shutdown();
    // First: a tool that waits for a picture would hold up the server's end.
    state.native_pictures.close();
    state.mcp.shutdown();
    state.memory_log.stop();
    if state.launch.is_mergetool() {
        // git mergetool trusts the exit code: 0 only after an explicit save.
        return state.mergetool_exit_code.load(Ordering::SeqCst);
    }
    0
}
