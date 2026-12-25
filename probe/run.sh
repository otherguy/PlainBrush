#!/bin/sh
# Runs the probe as an app and prints its output. Example: ./run.sh dump --wait 120
set -eu
cd "$(dirname "$0")"
mkdir -p ../captures
captures="$(cd ../captures && pwd)"
log="$captures/last-run.log"
: > "$log"
tail -f "$log" &
tail_pid=$!
trap 'kill "$tail_pid" 2>/dev/null || true' EXIT
# "open" starts the app outside this process group, so Ctrl-C does not reach it.
trap 'pkill -x sonicare-probe || true; exit 130' INT TERM
open -n -W --stdout "$log" --stderr "$log" ../.build/SonicareProbe.app --args "$@" --out "$captures" &
# A shell handles a signal at once during "wait", but only after the end of a foreground command.
wait $! || true
sleep 1
# "open" returns 0 for every exit code of the app.
if grep -Eq '^(FAILED|No brush found|usage:)' "$log"; then exit 1; fi
