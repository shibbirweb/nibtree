#!/bin/sh
# Builds the Rust core (src-tauri/native) as a static library and prints the flags Swift needs to find it:
#   flags="$(sh native/scripts/core.sh)" && swift build --package-path native/Kit $flags
# With --release it builds what the app ships. Only the flags go to standard output, cargo's words to the other one.
set -e
cd "$(dirname "$0")/../.."
profile=debug
release=
if [ "$1" = "--release" ]; then
  profile=release
  release=--release
fi
# The oldest macOS the app runs on, as in native/Kit/Package.swift. The C code in the core follows it too.
if [ "$(uname -s)" = Darwin ]; then
  export MACOSX_DEPLOYMENT_TARGET=14.0
fi
# rustc names the system libraries it needs ("native-static-libs"), to compare with native/Kit/Package.swift.
cargo rustc --locked --manifest-path src-tauri/Cargo.toml -p nibtree-native --lib --crate-type staticlib $release \
  -- --print native-static-libs >&2
folder="$PWD/src-tauri/target/$profile"
if [ ! -f "$folder/libnibtree_native.a" ]; then
  echo "No libnibtree_native.a in $folder" >&2
  exit 1
fi
echo "-Xlinker -L$folder"
