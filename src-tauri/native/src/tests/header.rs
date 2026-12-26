//! The C header Swift reads and the Rust side must say the same: names, order and types.

use crate::hooks::{TARGET_ALL, TARGET_ALL_BUT, TARGET_WINDOW};

const HEADER: &str = include_str!("../../../../native/Kit/Sources/CNibtree/include/nibtree.h");
const FUNCTIONS: &str = include_str!("../lib.rs");
const HOOKS: &str = include_str!("../hooks.rs");

/// Every type that crosses: in C, in Rust.
const TYPES: [(&str, &str); 13] = [
    ("void", ""),
    ("void *", "*mut c_void"),
    ("const uint8_t *", "*const u8"),
    ("bool", "bool"),
    ("size_t", "usize"),
    ("int32_t", "i32"),
    ("uint32_t", "u32"),
    ("uint64_t", "u64"),
    ("nibtree_bytes", "NibtreeBytes"),
    ("nibtree_hooks", "NibtreeHooks"),
    ("nibtree_reply", "ReplyCallback"),
    ("nibtree_event", "EventCallback"),
    ("nibtree_stream", "StreamCallback"),
];

/// A function, a callback or a struct: its name, its (name, type) parameters or fields, and what it returns.
type Shape = (String, Vec<(String, String)>, String);

fn rust_type(c_type: &str) -> String {
    let known = TYPES.iter().find(|(name, _)| *name == c_type);
    known.unwrap_or_else(|| panic!("{c_type} is not in TYPES")).1.to_string()
}

/// One line of code, without comments and C directives.
fn code(source: &str) -> String {
    let lines = source.lines().filter(|line| !line.starts_with('#') || line.starts_with("#["));
    let bare = lines.map(|line| line.split("//").next().unwrap_or_default());
    bare.flat_map(str::split_whitespace).collect::<Vec<&str>>().join(" ")
}

/// `const uint8_t *data` is the name `data` and the type `const uint8_t *`.
fn c_pair(declaration: &str) -> (String, String) {
    let declaration = declaration.trim();
    let name_at = declaration.rfind([' ', '*']).expect("a type and a name") + 1;
    (declaration[name_at..].to_string(), rust_type(declaration[..name_at].trim()))
}

fn c_pairs(list: &str, separator: char) -> Vec<(String, String)> {
    list.split(separator).map(str::trim).filter(|item| !item.is_empty() && *item != "void").map(c_pair).collect()
}

fn c_shapes() -> Vec<Shape> {
    let mut rest = code(HEADER);
    let mut shapes = Vec::new();
    while !rest.trim().is_empty() {
        // A struct ends with its name, not at the first semicolon.
        let from = if rest.trim_start().starts_with("typedef struct") { rest.find('}').unwrap() } else { 0 };
        let end = from + rest[from..].find(';').expect("a semicolon");
        let statement = rest[..end].trim().to_string();
        rest = rest[end + 1..].to_string();
        let shape = if let Some(callback) = statement.strip_prefix("typedef void (*") {
            let (name, params) = callback.split_once(")(").unwrap();
            (rust_type(name), c_pairs(params.trim_end_matches(')'), ','), String::new())
        } else if statement.starts_with("typedef struct") {
            let (_, body) = statement.split_once('{').unwrap();
            let (fields, name) = body.split_once('}').unwrap();
            (rust_type(name.trim()), c_pairs(fields, ';'), String::new())
        } else {
            let (head, params) = statement.split_once('(').unwrap();
            let (name, returns) = c_pair(head);
            (name, c_pairs(params.trim_end_matches(')'), ','), returns)
        };
        shapes.push(shape);
    }
    shapes
}

fn rust_pairs(list: &str) -> Vec<(String, String)> {
    let items = list.split(',').map(str::trim).filter(|item| !item.is_empty());
    let pairs = items.map(|item| item.trim_start_matches("pub ").split_once(": ").expect("a name and a type"));
    // A callback may be null, which C cannot say.
    let bare = |kind: &str| kind.trim_start_matches("Option<").trim_end_matches('>').to_string();
    pairs.map(|(name, kind)| (name.to_string(), bare(kind))).collect()
}

fn rust_shapes(source: &str) -> Vec<Shape> {
    let source = code(source);
    let mut shapes = Vec::new();
    for (at, marker) in source.match_indices("extern \"C\" fn") {
        let (name, rest) = source[at + marker.len()..].split_once('(').unwrap();
        let (params, rest) = rest.split_once(')').unwrap();
        let returns = rest.trim_start().strip_prefix("-> ").and_then(|after| after.split([' ', ';']).next());
        // `pub type Name = extern "C" fn(...)` has its name in front.
        let alias = source[..at].trim_end_matches([' ', '=']).rsplit(' ').next().unwrap_or_default();
        let name = if name.trim().is_empty() { alias } else { name.trim() };
        shapes.push((name.to_string(), rust_pairs(params), returns.unwrap_or_default().to_string()));
    }
    for (at, marker) in source.match_indices("#[repr(C)] #[derive(Clone, Copy)] pub struct ") {
        let (name, rest) = source[at + marker.len()..].split_once(" {").unwrap();
        let (fields, _) = rest.split_once('}').unwrap();
        shapes.push((name.to_string(), rust_pairs(fields), String::new()));
    }
    shapes
}

#[test]
fn the_header_and_rust_declare_the_same() {
    let mut c = c_shapes();
    let mut rust = rust_shapes(FUNCTIONS);
    rust.extend(rust_shapes(HOOKS));
    c.sort();
    rust.sort();
    assert_eq!(c.len(), 10, "five functions, three callbacks and two structs: {c:#?}");
    assert_eq!(c, rust);
}

#[test]
fn every_function_keeps_its_name_in_the_library() {
    let functions = FUNCTIONS.matches("extern \"C\" fn").count();
    assert_eq!(FUNCTIONS.matches("#[no_mangle]").count(), functions);
}

#[test]
fn the_event_targets_have_the_same_numbers() {
    let targets = [("ALL", TARGET_ALL), ("WINDOW", TARGET_WINDOW), ("ALL_BUT", TARGET_ALL_BUT)];
    for (name, number) in targets {
        let line = format!("#define NIBTREE_TARGET_{name} {number}");
        assert!(HEADER.lines().any(|header_line| header_line.trim_end() == line), "{line}");
    }
}
