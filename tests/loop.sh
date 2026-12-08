#!/usr/bin/env bash
# Checks what the follow loop logs as answers, failures and silence come and go, with a
# stand-in curl that always reports qBittorrent in sync, and a clock set by hand.
set -euo pipefail
# shellcheck source=proton-qbit-port
source "$(dirname "$0")/../proton-qbit-port"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
QBIT_API_KEY_FILE=$work/key
echo "test-key" >"$QBIT_API_KEY_FILE"
mkdir "$work/bin"
cat >"$work/bin/curl" <<'STUB_END'
#!/usr/bin/env bash
cat >/dev/null
echo '{"listen_port":45600}'
STUB_END
chmod +x "$work/bin/curl"
PATH=$work/bin:$PATH

failures=0
out=$work/out
check() { # description, wanted output of the last step
	local got
	got=$(cat "$out")
	if [[ $got != "$2" ]]; then
		printf 'FAIL %s: got %q, want %q\n' "$1" "$got" "$2"
		failures=$((failures + 1))
	fi
}

info='2000-01-01T00:00:00.000000+00:00 | proton.vpn.platform/port_forwarding.rs:240 | INFO |'
answer="$info Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 1, internal_port: 45600, external_port: 45600, lifetime_seconds: 60 }"
failure='2000-01-01T00:00:00.000000+00:00 | proton.vpn.platform/listener.rs:23 | ERROR | Port forwarding request failed.: Port Forwarding: Exhausted maximum retries'
lost_note="port forward lost (Port Forwarding: Exhausted maximum retries); the app retries every minute"
still_lost="warning: port forward still lost (Port Forwarding: Exhausted maximum retries); reconnect the VPN if it lasts"
silence="warning: no port-forwarding answer for ${SILENCE_SECONDS}s; VPN down, port forwarding off, or the app's log changed"

SECONDS=0
on_line "$answer" >"$out"
check "an answer" "in sync at 45600"

SECONDS=10
on_line "$failure" >"$out"
check "a lost forward is noted at once" "$lost_note"
on_line "$failure" >"$out"
check "a repeated failure is quiet" ""

SECONDS=60
on_tick >"$out"
check "no warning while the app retries" ""
on_line "$answer" >"$out"
check "the next answer marks the recovery" "in sync at 45600"

SECONDS=200
on_line "$failure" >"$out"
check "a second loss is noted" "$lost_note"
SECONDS=$((200 + FRESH_SECONDS))
on_tick >"$out"
check "a loss that lasts is a warning" "$still_lost"
SECONDS=$((200 + 2 * SILENCE_SECONDS))
on_line "$failure" >"$out"
on_tick >>"$out"
check "a long loss is not also reported as silence" ""

on_line "$answer" >"$out"
check "recovery after a long loss" "in sync at 45600"
SECONDS=$((SECONDS + SILENCE_SECONDS))
on_tick >"$out"
check "silence without a failure" "$silence"
on_tick >"$out"
check "silence is noted once" ""

if ((failures)); then
	exit 1
fi
echo "loop: all cases pass"
