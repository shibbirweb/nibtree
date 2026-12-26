//! The desktop app's real windows: making them, their bounds, the saved session and the app loop's window
//! events. Only with the `desktop` feature; in the browser, tabs stand in for windows (src/lib/browser).

#[cfg(any(windows, target_os = "linux"))]
use std::path::Path;
use std::sync::atomic::Ordering;

use tauri::{
    AppHandle, LogicalPosition, LogicalSize, Manager, PhysicalPosition, PhysicalSize, WebviewUrl, WebviewWindow,
    WebviewWindowBuilder, Window, WindowEvent,
};

use super::{publish, release_window_state, save_at_quit, save_session, saved_place, saved_windows, Pair, MIN_SIZE};
use crate::error::{AppError, AppResult};
use crate::state::AppState;
#[cfg(any(windows, target_os = "linux"))]
use crate::windows::Shown;
use crate::windows::{self, Bounds, WindowOpen};

/// The size of tauri.conf.json's window, for windows made here.
const DEFAULT_SIZE: (f64, f64) = (1400.0, 880.0);
/// Where the window buttons go (macOS), the same as `trafficLightPosition` in tauri.conf.json.
#[cfg(target_os = "macos")]
const TRAFFIC_LIGHTS: (f64, f64) = (14.0, 23.5);
pub(super) const DEFAULT_TITLE: &str = "Nibtree";

/// Windows and Linux: a second start of the app hands its arguments here and exits (tauri-plugin-single-instance).
/// A folder or workspace file opens like Open Folder in New Window, or focuses the window showing it;
/// with nothing to open, the last focused window comes to the front.
#[cfg(any(windows, target_os = "linux"))]
pub fn on_second_launch(app: &AppHandle, args: &[String], cwd: &str) {
    let state = app.state::<AppState>();
    let Some(open) = windows::open_for_arguments(args.get(1..).unwrap_or_default(), Path::new(cwd)) else {
        let window_label = state.window_book().focused().unwrap_or_else(|| windows::MAIN_LABEL.to_string());
        focus_window(app, &window_label);
        return;
    };
    let wanted = Shown::resolve(open.clone());
    if let Some(window_label) = state.window_book().owner(&wanted, None) {
        focus_window(app, &window_label);
        return;
    }
    let window_label = state.window_book().new_label();
    if create_window(app, &window_label, Some(open), None, None).is_ok() {
        focus_window(app, &window_label);
    }
}

/// Opens a new window. `intent` is what its page opens; None lets the page decide.
pub(super) fn create_window(
    app: &AppHandle,
    window_label: &str,
    intent: Option<WindowOpen>,
    position: Option<Pair>,
    size: Option<Pair>,
) -> AppResult<WebviewWindow> {
    let (width, height) = size.unwrap_or(DEFAULT_SIZE);
    app.state::<AppState>().window_book().add(
        window_label,
        intent,
        position.map(|(x, y)| Bounds { x, y, width, height }),
    );
    let mut builder = WebviewWindowBuilder::new(app, window_label, WebviewUrl::default())
        .title(DEFAULT_TITLE)
        .inner_size(width, height)
        .min_inner_size(MIN_SIZE.0, MIN_SIZE.1);
    builder = match position {
        Some((x, y)) => builder.position(x, y),
        None => builder.center(),
    };
    builder = mac_title_bar(builder);
    builder.build().map_err(|err| {
        app.state::<AppState>().window_book().remove(window_label);
        AppError::invalid(format!("Could not open a window: {err}"))
    })
}

/// Like the main window in tauri.conf.json: no system title strip on macOS, so the close, minimize and zoom buttons
/// sit at the left of the app's own top bar, centered on its back arrow.
#[cfg(target_os = "macos")]
fn mac_title_bar<'a, R: tauri::Runtime, M: tauri::Manager<R>>(
    builder: WebviewWindowBuilder<'a, R, M>,
) -> WebviewWindowBuilder<'a, R, M> {
    builder
        .title_bar_style(tauri::TitleBarStyle::Overlay)
        .hidden_title(true)
        .traffic_light_position(tauri::LogicalPosition::new(TRAFFIC_LIGHTS.0, TRAFFIC_LIGHTS.1))
}

#[cfg(not(target_os = "macos"))]
fn mac_title_bar<'a, R: tauri::Runtime, M: tauri::Manager<R>>(
    builder: WebviewWindowBuilder<'a, R, M>,
) -> WebviewWindowBuilder<'a, R, M> {
    builder
}

pub(super) fn focus_window(app: &AppHandle, window_label: &str) {
    if let Some(window) = app.get_webview_window(window_label) {
        let _ = window.unminimize();
        let _ = window.show();
        let _ = window.set_focus();
    }
}

pub(super) fn current_bounds(window: &Window) -> Option<Bounds> {
    logical_bounds(window.scale_factor().ok()?, window.outer_position().ok()?, window.inner_size().ok()?)
}

fn webview_bounds(window: &WebviewWindow) -> Option<Bounds> {
    logical_bounds(window.scale_factor().ok()?, window.outer_position().ok()?, window.inner_size().ok()?)
}

fn logical_bounds(scale: f64, position: PhysicalPosition<i32>, size: PhysicalSize<u32>) -> Option<Bounds> {
    let position = position.to_logical::<f64>(scale);
    let size = size.to_logical::<f64>(scale);
    Some(Bounds {
        x: position.x,
        y: position.y,
        width: size.width,
        height: size.height,
    })
}

/// The screens now, in logical pixels, to check saved positions against.
fn screens(app: &AppHandle) -> Vec<Bounds> {
    app.available_monitors()
        .unwrap_or_default()
        .iter()
        .map(|monitor| {
            let scale = monitor.scale_factor();
            let position = monitor.position().to_logical::<f64>(scale);
            let size = monitor.size().to_logical::<f64>(scale);
            Bounds {
                x: position.x,
                y: position.y,
                width: size.width,
                height: size.height,
            }
        })
        .collect()
}

/// At start: registers the main window and reopens the other windows of the last session
/// ("Reopen windows on start"). A folder on the command line opens only that folder.
pub fn restore_at_start(app: &AppHandle) {
    let state = app.state::<AppState>();
    state.window_book().add(windows::MAIN_LABEL, None, None);
    let launch_folder = match &state.launch {
        crate::state::LaunchMode::App { repo_path } => repo_path.is_some(),
        crate::state::LaunchMode::MergeTool { .. } => return,
    };
    let screens = screens(app);
    let mut entries = saved_windows(launch_folder).into_iter();
    if let Some(first) = entries.next() {
        state.window_book().add(windows::MAIN_LABEL, Some(first.open.clone()), first.bounds);
        if let Some(main) = app.get_webview_window(windows::MAIN_LABEL) {
            let (position, size) = saved_place(&first, &screens);
            if let Some((width, height)) = size {
                let _ = main.set_size(LogicalSize::new(width, height));
            }
            if let Some((x, y)) = position {
                let _ = main.set_position(LogicalPosition::new(x, y));
            }
        }
    }
    for entry in entries {
        let window_label = state.window_book().new_label();
        let (position, size) = saved_place(&entry, &screens);
        let _ = create_window(app, &window_label, Some(entry.open), position, size);
    }
    publish(&state);
}

/// Window events from the app loop: focus (for the MCP tools and the menu), position and
/// size (for the session) and closing (frees what the window owned).
pub fn on_window_event(app: &AppHandle, window_label: &str, event: &WindowEvent) {
    let state = app.state::<AppState>();
    match event {
        WindowEvent::Focused(true) => {
            state.window_book().focus(window_label);
            publish(&state);
        }
        WindowEvent::Moved(_) | WindowEvent::Resized(_) => {
            let bounds = app.get_webview_window(window_label).and_then(|window| webview_bounds(&window));
            if let Some(bounds) = bounds {
                state.window_book().set_bounds(window_label, bounds);
            }
        }
        WindowEvent::Destroyed => {
            if state.quitting.load(Ordering::SeqCst) {
                return;
            }
            state.window_book().remove(window_label);
            publish(&state);
            release_window(app, window_label);
        }
        _ => {}
    }
}

/// Frees what a closed window owned, off the main thread: stopping watchers and shells waits for threads.
fn release_window(app: &AppHandle, window_label: &str) {
    let label = window_label.to_string();
    let app = app.clone();
    tauri::async_runtime::spawn_blocking(move || {
        release_window_state(app.state::<AppState>().inner(), &label);
        save_session(app.state::<AppState>().inner());
    });
}

/// The app is about to quit: every window stays in the session (Cmd+Q closes them all at once).
pub fn on_quit(app: &AppHandle) {
    save_at_quit(app.state::<AppState>().inner());
}
