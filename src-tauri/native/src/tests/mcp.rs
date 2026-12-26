//! The MCP server with a played Swift side: pictures, a port that is taken, and the link of the command line tool.

use std::net::TcpListener;
use std::sync::MutexGuard;
use std::time::{Duration, Instant};

use nibtree_cli::Client as McpClient;
use serde_json::{json, Map, Value};

use super::support::{sandbox_home, state_file, Client, Seen};
use crate::bridge::BridgeCall;
use crate::hooks::TARGET_WINDOW;

const PNG: &[u8] = b"\x89PNG not really one";

/// A client whose server runs on a free port, and what talks to that. The guard is for mcp.json and state.json.
fn serving(windows: &[&str]) -> (MutexGuard<'static, ()>, Client, McpClient) {
    let turn = state_file();
    let client = Client::start();
    client.call("save_config", json!({ "configName": "state", "value": {} })).unwrap();
    if !windows.is_empty() {
        client.call("native_window_restore", json!({ "screens": [], "launchFolder": false })).unwrap();
    }
    for _ in windows.iter().skip(1) {
        client.call("native_window_open", json!({ "folderPaths": [], "workspaceFile": null })).unwrap();
    }
    let status = configure(&client, true, free_port());
    assert_eq!(status["error"], Value::Null, "{status}");
    let port = u16::try_from(status["port"].as_u64().unwrap()).unwrap();
    let server = McpClient::new(port, status["token"].as_str().unwrap().to_string());
    (turn, client, server)
}

fn configure(client: &Client, is_on: bool, port: u16) -> Value {
    let args = json!({ "enabled": is_on, "cliEnabled": is_on, "port": port, "toolStates": {} });
    client.call("mcp_configure", args).unwrap()
}

fn free_port() -> u16 {
    TcpListener::bind(("127.0.0.1", 0)).unwrap().local_addr().unwrap().port()
}

fn take_screenshot(server: &McpClient) -> Result<Value, String> {
    server.call("take_screenshot", &Map::new())
}

fn text(result: &Value) -> String {
    result["content"][0]["text"].as_str().unwrap_or_default().to_string()
}

/// The request that comes after `known` others, as (window, request id).
fn picture_request(client: &Client, known: usize) -> (String, u64) {
    client.recorder.wait_for("mcp-picture-request", |seen| {
        let mut requests = seen.iter().filter_map(|item| match item {
            Seen::Event { target, window, name, payload } if name == "mcp-picture-request" => {
                assert_eq!(*target, TARGET_WINDOW);
                Some((window.clone(), payload["requestId"].as_u64().unwrap()))
            }
            _ => None,
        });
        requests.nth(known)
    })
}

fn answer(client: &Client, window_label: &str, args: Value, png: &[u8]) -> Result<Value, Value> {
    client.recorder.answer(client.send(BridgeCall {
        window: window_label.into(),
        command: b"native_mcp_picture".to_vec(),
        args: args.to_string().into_bytes(),
        raw: png.to_vec(),
        ..BridgeCall::default()
    }))
}

#[test]
fn the_window_focused_last_draws_the_picture_or_says_why_not() {
    let (_turn, client, server) = serving(&["main", "window-2"]);
    std::thread::scope(|scope| {
        let asking = scope.spawn(|| take_screenshot(&server));
        let (window_label, request_id) = picture_request(&client, 0);
        assert_eq!(window_label, "main", "the first one, as none was focused");
        // An answer to another request changes nothing.
        answer(&client, "main", json!({ "requestId": request_id + 7, "error": "other" }), b"").unwrap();
        answer(&client, "main", json!({ "requestId": request_id, "error": null }), PNG).unwrap();
        let result = asking.join().unwrap().unwrap();
        assert_ne!(result["isError"], true, "{result}");
        assert!(result.to_string().contains("image/png"), "{result}");
    });

    client.recorder.answer(client.send_in("window-2", "native_window_focused", json!({}))).unwrap();
    for (number, (error, expected)) in
        [(json!("The window has no content"), "The window has no content"), (Value::Null, "gave no picture")]
            .into_iter()
            .enumerate()
    {
        std::thread::scope(|scope| {
            let asking = scope.spawn(|| take_screenshot(&server));
            let (window_label, request_id) = picture_request(&client, number + 1);
            assert_eq!(window_label, "window-2");
            answer(&client, "window-2", json!({ "requestId": request_id, "error": error }), b"").unwrap();
            let result = asking.join().unwrap().unwrap();
            assert_eq!(result["isError"], true, "{result}");
            assert!(text(&result).contains(expected), "{result}");
        });
    }
    let error = answer(&client, "main", json!({ "requestId": "x" }), PNG).unwrap_err();
    super::assert_invalid(&error, "native_mcp_picture");
    client.bridge.shutdown();
}

#[test]
fn without_a_window_nobody_is_asked() {
    let (_turn, client, server) = serving(&[]);
    let result = take_screenshot(&server).unwrap();
    assert_eq!(result["isError"], true, "{result}");
    assert!(text(&result).contains("not ready"), "{result}");
    client.bridge.shutdown();
}

#[test]
fn ending_the_app_wakes_a_tool_that_waits_for_a_picture() {
    let (_turn, client, server) = serving(&["main"]);
    std::thread::scope(|scope| {
        let asking = scope.spawn(|| take_screenshot(&server));
        picture_request(&client, 0);
        let start = Instant::now();
        assert_eq!(client.bridge.shutdown(), 0);
        // Told that the app closes, or cut off with the connection: both are an end.
        if let Ok(result) = asking.join().unwrap() {
            assert!(text(&result).contains("closing"), "{result}");
        }
        assert!(start.elapsed() < Duration::from_secs(8), "it waited for the picture");
    });
    let file = std::fs::read_to_string(sandbox_home().join(".nibtree-native/mcp.json")).unwrap();
    assert!(file.contains("token") && !file.contains("port") && !file.contains("pid"), "{file}");
}

#[test]
fn the_command_line_tool_says_why_the_server_does_not_run() {
    let (_turn, client, _server) = serving(&["main"]);
    let config_dir = sandbox_home().join(".nibtree-native");
    let status = || {
        let (mut out, mut err) = (Vec::new(), Vec::new());
        let code = nibtree_cli::run_with(&["status".to_string()], &config_dir, &mut out, &mut err);
        (code, String::from_utf8(out).unwrap() + &String::from_utf8(err).unwrap())
    };
    assert_eq!(status().0, 0, "{}", status().1);

    // As when the current app has the port.
    let other = TcpListener::bind(("127.0.0.1", 0)).unwrap();
    let port = other.local_addr().unwrap().port();
    let taken = configure(&client, true, port);
    assert_eq!(taken["running"], false);
    let (code, words) = status();
    assert_eq!(code, 2);
    assert!(words.contains(&format!("Port {port} is already in use")), "{words}");

    drop(other);
    assert_eq!(configure(&client, true, port)["error"], Value::Null, "the same settings try again");
    assert_eq!(status().0, 0);
    configure(&client, false, port);
    let (code, words) = status();
    assert!(code == 2 && words.contains("both off"), "{words}");
    TcpListener::bind(("127.0.0.1", port)).expect("the port is free again");
    client.bridge.shutdown();
}

#[cfg(unix)]
#[test]
fn the_link_has_a_name_of_its_own() {
    let client = Client::start();
    let folder = sandbox_home().join(".local/bin");
    std::fs::create_dir_all(&folder).unwrap();
    let current = folder.join("nibtree");
    std::fs::write(&current, "the current app").unwrap();
    let status = client.call("cli_install", json!({})).unwrap();
    let link = folder.join("nibtree-native");
    assert!(link.is_symlink());
    assert!(status["cliInstalledPath"].as_str().unwrap().ends_with("/.local/bin/nibtree-native"), "{status}");
    assert_eq!(client.call("cli_uninstall", json!({})).unwrap()["cliInstalledPath"], Value::Null);
    assert!(!link.is_symlink());
    assert_eq!(std::fs::read_to_string(&current).unwrap(), "the current app");
}
