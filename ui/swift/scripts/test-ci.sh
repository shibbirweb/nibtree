#!/bin/sh
# Runs the library's tests in CI, so that a test that hangs or crashes says so and never passes for a success:
# - `script` gives the tests a terminal, so each line is written at once; into a pipe the last ones are lost. It forgets
#   a death by a signal, so the last line of the tests decides, not its status.
# - Tests that do not end in six minutes (with their build they take two) show where they are, and are stopped.
# - A crash shows its report.
cd "$(dirname "$0")"
log="$(mktemp)"
started="$(mktemp)"
(
  sleep 360
  for pid in $(pgrep -f swiftpm-testing); do
    sample "$pid" 3 -mayDie | head -n 250
    kill -9 "$pid"
  done
) &
watchdog=$!
script -q "$log" sh test.sh "$@"
kill "$watchdog" 2>/dev/null
if grep -aq "Test run with .* passed after" "$log"; then
  exit 0
fi
echo "The tests failed or did not get to their end."
sleep 8
reports="$HOME/Library/Logs/DiagnosticReports"
find "$reports" -name "*.ips" -newer "$started" 2>/dev/null | head -n 3 | while read -r report; do
  python3 - "$report" <<'PYTHON'
import json
import sys

body = json.loads(open(sys.argv[1]).read().split("\n", 1)[1])
print(body.get("exception"), body.get("termination"), body.get("asi"))
images = body.get("usedImages", [])
frames = list(body.get("lastExceptionBacktrace") or [])
for thread in body.get("threads", []):
    if thread.get("triggered"):
        frames += thread.get("frames", [])
for frame in frames[:90]:
    image = images[frame.get("imageIndex", 0)].get("name", "?")
    print("  ", image, frame.get("symbol", hex(frame.get("imageOffset", 0))))
PYTHON
done
exit 1
