//! The calls by which the native macOS app tells the window book (windows.rs) what its AppKit windows do, and asks it
//! what to open. Their names begin with `native_window`, and only the bridge (src-tauri/native) answers them: they are
//! no commands of the desktop app or the browser version. commands/window/desktop.rs does the same for Tauri's windows.

use std::sync::atomic::Ordering;

use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};

use crate::browser::Runtime;
use crate::commands::blocking;
use crate::commands::window::{publish, save_at_quit, save_session, saved_place, saved_windows, Pair};
use crate::error::{AppError, AppResult};
use crate::host::{reply_value, HostApp, Reply};
use crate::state::AppState;
use crate::windows::{self, Bounds, Shown, WindowOpen};

const PREFIX: &str = "native_window";

#[derive(Debug, Serialize)]
struct Position {
    x: f64,
    y: f64,
}

#[derive(Debug, Serialize)]
struct Size {
    width: f64,
    height: f64,
}

/// A window to make.
#[derive(Debug, Serialize)]
struct NativeWindow {
    label: String,
    /// What it opens; None lets the window decide: the folder of the command line, else the last session.
    open: Option<WindowOpen>,
    /// None: the middle of the screen.
    position: Option<Position>,
    /// None: the usual size.
    size: Option<Size>,
}

impl NativeWindow {
    fn new(label: String, open: Option<WindowOpen>, (position, size): (Option<Pair>, Option<Pair>)) -> NativeWindow {
        NativeWindow {
            label,
            open,
            position: position.map(|(x, y)| Position { x, y }),
            size: size.map(|(width, height)| Size { width, height }),
        }
    }
}

#[derive(Debug, Serialize)]
struct NativeWindowOpened {
    window: NativeWindow,
    /// That window is open already and shows it: focus it instead of making one.
    existing: bool,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct RestoreArgs {
    /// Counted from the top left of the first screen, downward, as every place here.
    screens: Vec<Bounds>,
    /// A folder came on the command line: only that one opens.
    launch_folder: bool,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ShownArgs {
    folder_paths: Vec<String>,
    workspace_file: Option<String>,
    title: String,
}

#[derive(Deserialize)]
struct MovedArgs {
    bounds: Bounds,
}

pub fn is_window_call(command_name: &str) -> bool {
    command_name.starts_with(PREFIX)
}

/// Runs one of the calls for the window `window_label`. Each changes the book before it waits for anything, except
/// where paths are resolved first, so calls made one after the other keep their order.
pub fn call(runtime: &Runtime, command_name: &str, args: Map<String, Value>, window_label: &str) -> Reply {
    let app = runtime.app();
    let label = window_label.to_string();
    let args = Value::Object(args);
    match command_name {
        "native_window_restore" => Box::pin(async move { reply_value(restore(app, read(args)?).await?) }),
        "native_window_open" => Box::pin(async move { reply_value(open(app, label, read(args)?).await?) }),
        "native_window_owner" => Box::pin(async move { reply_value(owner(app, label, read(args)?).await?) }),
        "native_window_shown" => Box::pin(async move { done(shown(app, label, read(args)?).await) }),
        "native_window_moved" => Box::pin(async move { done(moved(&app, &label, read(args)?)) }),
        "native_window_focused" => Box::pin(async move { done(focused(&app, &label)) }),
        "native_window_closed" => Box::pin(async move { done(closed(app, label).await) }),
        "native_window_quit" => Box::pin(async move { done(quit(app).await) }),
        _ => {
            let message = format!("Unknown command: {command_name}");
            Box::pin(async move { Err(AppError::invalid(message)) })
        }
    }
}

fn read<T: DeserializeOwned>(args: Value) -> AppResult<T> {
    serde_json::from_value(args).map_err(|err| AppError::invalid(format!("The arguments of a window call: {err}")))
}

/// The answer of a call that only says that it is done.
fn done(result: AppResult<()>) -> AppResult<Value> {
    result.map(|()| Value::Null)
}

fn is_quitting(state: &AppState) -> bool {
    state.quitting.load(Ordering::SeqCst)
}

/// At start: the windows to make, `main` first, already in the book.
async fn restore(app: HostApp, args: RestoreArgs) -> AppResult<Vec<NativeWindow>> {
    blocking(move || {
        let state = app.state();
        let saved = if state.launch.is_mergetool() { Vec::new() } else { saved_windows(args.launch_folder) };
        let mut found: Vec<NativeWindow> = Vec::new();
        for entry in saved {
            let place = saved_place(&entry, &args.screens);
            let mut book = state.window_book();
            let label = if found.is_empty() { windows::MAIN_LABEL.to_string() } else { book.new_label() };
            book.add(&label, Some(entry.open.clone()), entry.bounds);
            found.push(NativeWindow::new(label, Some(entry.open), place));
        }
        if found.is_empty() {
            state.window_book().add(windows::MAIN_LABEL, None, None);
            found.push(NativeWindow::new(windows::MAIN_LABEL.to_string(), None, (None, None)));
        }
        publish(state);
        Ok(found)
    })
    .await
}

/// File > New Window (no folders) or Open Folder in New Window, asked by the window `label`.
async fn open(app: HostApp, label: String, open: WindowOpen) -> AppResult<NativeWindowOpened> {
    if app.state().launch.is_mergetool() {
        return Err(AppError::invalid("New windows are not available while merging"));
    }
    blocking(move || {
        let state = app.state();
        let wanted = Shown::resolve(open.clone());
        // Asked and added under one lock, so the same folder asked for twice at once gets one window.
        let mut book = state.window_book();
        if let Some(owner) = book.owner(&wanted, None) {
            let window = NativeWindow::new(owner, None, (None, None));
            return Ok(NativeWindowOpened { window, existing: true });
        }
        let position = book.bounds(&label).as_ref().map(windows::cascade);
        let new_label = book.new_label();
        book.add(&new_label, Some(open.clone()), None);
        drop(book);
        publish(state);
        let window = NativeWindow::new(new_label, Some(open), (position, None));
        Ok(NativeWindowOpened { window, existing: false })
    })
    .await
}

/// The other window that shows this already, for a window that is about to replace its workspace.
async fn owner(app: HostApp, label: String, open: WindowOpen) -> AppResult<Option<String>> {
    blocking(move || {
        let wanted = Shown::resolve(open);
        let owner = app.state().window_book().owner(&wanted, Some(&label));
        Ok(owner)
    })
    .await
}

/// What the window shows now. A window that closed meanwhile does not come back into the book.
async fn shown(app: HostApp, label: String, args: ShownArgs) -> AppResult<()> {
    blocking(move || {
        let state = app.state();
        let folder_paths = args.folder_paths.clone();
        let shown = Shown::resolve(WindowOpen {
            folder_paths: args.folder_paths,
            workspace_file: args.workspace_file,
        });
        if is_quitting(state) || !state.window_book().set_shown(&label, shown, &args.title) {
            return Ok(());
        }
        state.preview_folders.set(&label, &folder_paths);
        publish(state);
        save_unless_quitting(state);
        Ok(())
    })
    .await
}

/// The window has another place or size.
fn moved(app: &HostApp, label: &str, args: MovedArgs) -> AppResult<()> {
    app.state().window_book().set_bounds(label, args.bounds);
    Ok(())
}

/// The window is the one in front.
fn focused(app: &HostApp, label: &str) -> AppResult<()> {
    app.state().window_book().focus(label);
    publish(app.state());
    Ok(())
}

/// The window closed. Told before the app releases it, which frees what it owned (`Runtime::release_tab`).
async fn closed(app: HostApp, label: String) -> AppResult<()> {
    if is_quitting(app.state()) {
        return Ok(());
    }
    app.state().window_book().remove(&label);
    publish(app.state());
    blocking(move || {
        save_unless_quitting(app.state());
        Ok(())
    })
    .await
}

/// The app ends: the windows open now are the ones that come back, and nothing changes the session after this.
async fn quit(app: HostApp) -> AppResult<()> {
    blocking(move || {
        save_at_quit(app.state());
        Ok(())
    })
    .await
}

fn save_unless_quitting(state: &AppState) {
    if !is_quitting(state) {
        save_session(state);
    }
}
