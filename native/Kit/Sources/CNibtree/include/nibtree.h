// The C interface of the Rust core (src-tauri/native). Its Rust side is src-tauri/native/src/lib.rs and hooks.rs, and a
// Rust test keeps the two equal, so each declaration here stays on the form it has.
#ifndef NIBTREE_H
#define NIBTREE_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// Bytes, not ended by a zero. NULL with length 0 is empty. Text and JSON are UTF-8.
// The receiver copies what it keeps: they are valid only during the call that passes them, both ways.
typedef struct nibtree_bytes {
    const uint8_t *data;
    size_t length;
} nibtree_bytes;

// Which windows an event is for: all, the one named, or all but the one named.
#define NIBTREE_TARGET_ALL 0
#define NIBTREE_TARGET_WINDOW 1
#define NIBTREE_TARGET_ALL_BUT 2

// The callbacks run on the core's threads, several at once. What one thread sends arrives in order, and a call's
// events and stream messages arrive before its reply.

// The answer to nibtree_call, once per call_id: the result, or with ok false an error { kind, message }.
typedef void (*nibtree_reply)(void *context, uint64_t call_id, bool ok, nibtree_bytes json);

// An event with its JSON payload. The window is empty for NIBTREE_TARGET_ALL.
// "exit-requested" { code } asks the program to end (the merge tool after Save or Cancel).
typedef void (*nibtree_event)(void *context, uint32_t target, nibtree_bytes window, nibtree_bytes name,
                              nibtree_bytes json);

// A message of the stream a call got as its argument "__CHANNEL__:<channel_id>": raw bytes, or JSON.
typedef void (*nibtree_stream)(void *context, uint32_t channel_id, bool raw, nibtree_bytes bytes);

typedef struct nibtree_hooks {
    nibtree_reply reply;
    nibtree_event event;
    nibtree_stream stream;
} nibtree_hooks;

// First thing in main: answers a start by git (a password prompt) or as the command line tool, and returns its exit
// code, or -1 when the app goes on.
int32_t nibtree_prepare(void);

// Starts the core with ~/.nibtree-native. The context comes back in every callback and must stay valid until the
// process ends. False when the core already runs, a callback is missing or it cannot start.
bool nibtree_start(nibtree_hooks hooks, void *context);

// Runs a command for a window and returns at once. Args is a JSON object, or empty; raw is an editor's text for the
// commands that take bytes. Calls start in order. One made before nibtree_start is answered with an error at the start.
void nibtree_call(uint64_t call_id, nibtree_bytes window, nibtree_bytes command, nibtree_bytes args, nibtree_bytes raw);

// A window closed: its watchers, terminals and searches end.
void nibtree_release_window(nibtree_bytes window);

// Ends every terminal, the MCP server and the memory log, which may take a few seconds, and returns the exit code for
// the process. Later calls are answered with an error, and no event or stream message starts anymore.
int32_t nibtree_shutdown(void);

#endif
