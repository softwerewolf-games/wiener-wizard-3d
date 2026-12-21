#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
engine="${GODOT:-../.tools/godot-4.8/Godot.app/Contents/MacOS/Godot}"
results=$(mktemp -d)
echo "Session logs in $results"
launch() {
    local display=(--headless)
    local extras=(--bot)
    if [[ "$2" = host && "${CAPTURE:-0}" = 1 ]]; then
        display=(--audio-driver Dummy)
        extras=(--bot --capture)
    fi
    "$engine" "${display[@]}" --log-file "$results/$1.log" -- "--$2" "${extras[@]}" >"$results/$1.txt" 2>&1 &
    pids+=("$!")
}
pids=()
launch server host
sleep 1
for n in 1 2 3; do launch "peer-$n" join; done
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=1; done
grep -h 'TEST_SUMMARY' "$results"/*.txt || status=1
if grep -hE 'SCRIPT ERROR|ERROR:' "$results"/*.txt | sort -u | head -25 | grep .; then status=1; fi
exit "$status"
