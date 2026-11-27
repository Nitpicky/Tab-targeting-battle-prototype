#!/usr/bin/env bash
# Headless smoke test. Must pass before review.
#   GODOT=/path/to/godot-4.7.2 tests/run_smoke.sh
# Steps: import -> compile check -> gameplay smoke -> ENet loopback (2 processes).
# Fails on any SCRIPT ERROR / parse error in any log.
set -uo pipefail

GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOGS="${LOG_DIR:-$(mktemp -d)}"
PORT="${NET_PORT:-24599}"
status=0

run() { # name, timeout, args...
	local name="$1" t="$2"; shift 2
	timeout "$t" "$GODOT" --headless --path "$ROOT" "$@" >"$LOGS/$name.log" 2>&1
	local code=$?
	if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" "$LOGS/$name.log"; then
		echo "[$name] script errors:"; grep -E -A2 "SCRIPT ERROR|Parse Error|Failed to load script" "$LOGS/$name.log" | head -30
		code=1
	fi
	return $code
}

echo "Godot: $("$GODOT" --version 2>/dev/null)   logs: $LOGS"

run import 300 --import || true

if run compile 120 --quit-after 600 res://tests/compile_check.tscn; then echo "PASS compile check"
else echo "FAIL compile check"; tail -5 "$LOGS/compile.log"; status=1; fi

if run smoke 600 --fixed-fps 60 res://tests/smoke/smoke_test.tscn; then grep "SMOKE RESULT" "$LOGS/smoke.log"
else echo "FAIL gameplay smoke"; grep -E "FAIL|  - |RESULT" "$LOGS/smoke.log"; status=1; fi

run net_server 60 res://tests/net/net_smoke.tscn -- --role=server --port="$PORT" &
server_pid=$!
sleep 2
run net_client 60 res://tests/net/net_smoke.tscn -- --role=client --port="$PORT"
client_code=$?
wait $server_pid
server_code=$?
if [ $client_code -eq 0 ] && [ $server_code -eq 0 ]; then echo "PASS net loopback (ENet, 2 processes)"
else
	echo "FAIL net loopback (client=$client_code server=$server_code)"
	grep -E "NET SMOKE|  - " "$LOGS/net_client.log" "$LOGS/net_server.log"
	status=1
fi

[ $status -eq 0 ] && echo "SMOKE: ALL PASSED" || echo "SMOKE: FAILED"
exit $status
