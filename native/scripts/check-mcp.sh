#!/bin/sh
# Starts the native app with its MCP server and tries the command line tool on it:
#   check-mcp.sh <NibtreeNative> <messy demo> [<picture.png>]
# The app gets a home of its own and stays behind other windows, so this is safe beside someone who works.
set -e
program=$1
demo=$2
home=$(mktemp -d)
picture=${3:-$home/window.png}
app=
end() {
  [ -z "$app" ] || kill "$app" 2>/dev/null || true
  rm -rf "$home"
}
trap end EXIT
fail() {
  echo "::error::$1"
  cat "$home/app.log" 2>/dev/null || true
  exit 1
}

# Never the current app's port, 48731.
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
settings=$home/.nibtree-native
mkdir -p "$settings"
printf '{"mcpEnabled": true, "cliEnabled": true, "mcpPort": %s}\n' "$port" > "$settings/settings.json"

export HOME="$home" GIT_CONFIG_NOSYSTEM=1
NIBTREE_IN_BACKGROUND=1 "$program" "$demo" > "$home/app.log" 2>&1 &
app=$!

tries=0
until "$program" cli status > "$home/status" 2>&1; do
  tries=$((tries + 1))
  [ "$tries" -lt 60 ] || fail "no server after 30 seconds: $(cat "$home/status")"
  sleep 0.5
done
cat "$home/status"
grep -q "127.0.0.1:$port/mcp" "$home/status" || fail "the server is not on port $port"

"$program" cli tools > "$home/tools"
grep -q '^git_status ' "$home/tools" || fail "git_status is not among the tools"
grep -q '^open_file ' "$home/tools" || fail "open_file is not among the tools"
"$program" cli tools --all > "$home/all"
case $program in
  */debug/*) ;;
  *) ! grep -q '^test_' "$home/all" || fail "a released app lists the tools for tests" ;;
esac

# The folder opens a moment after the server starts.
tries=0
until "$program" cli call git_status repoPath="$demo/apps/web" > "$home/git" 2>&1; do
  tries=$((tries + 1))
  [ "$tries" -lt 60 ] || fail "git_status: $(cat "$home/git")"
  sleep 0.5
done
grep -q 'branch' "$home/git" || fail "git_status answered: $(cat "$home/git")"
"$program" cli call open_file filePath="$demo/apps/web/README.md" line=1 > "$home/open" 2>&1 \
  || fail "open_file: $(cat "$home/open")"

"$program" cli screenshot "$picture" || fail "no picture"
# As large as a new window, two pixels for each point, and not one color only.
python3 - "$picture" <<'PYTHON' || fail "the picture is not one of a window"
import struct, sys, zlib
data = open(sys.argv[1], "rb").read()
width, height, depth, kind = struct.unpack(">IIBB", data[16:26])
at, packed = 8, b""
while at < len(data):
    length, name = struct.unpack(">I4s", data[at:at + 8])
    packed += data[at + 8:at + 8 + length] if name == b"IDAT" else b""
    at += length + 12
raw = zlib.decompress(packed)
print(f"{width} x {height} pixels, {len(set(raw[1::4001]))} values")
sys.exit(0 if width >= 1920 and height >= 1200 and len(set(raw[1::4001])) > 4 else 1)
PYTHON

# A normal end, as Quit does.
osascript -l JavaScript -e 'function run(args) {
  ObjC.import("AppKit");
  const app = $.NSRunningApplication.runningApplicationWithProcessIdentifier(Number(args[0]));
  return app.terminate;
}' "$app" > /dev/null
tries=0
while kill -0 "$app" 2>/dev/null; do
  tries=$((tries + 1))
  [ "$tries" -lt 60 ] || fail "the app did not end"
  sleep 0.5
done
app=
grep -q '"token"' "$settings/mcp.json" || fail "mcp.json has no token"
! grep -qE '"(port|pid)"' "$settings/mcp.json" || fail "mcp.json still names a server"
echo "The server and the command line tool work"
