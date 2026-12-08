#!/usr/bin/env bash
# Checks which Proton log lines yield a forwarded port, and which report a lost forward.
set -euo pipefail
# shellcheck source=proton-qbit-port
source "$(dirname "$0")/../proton-qbit-port"

failures=0
expect() { # line, wanted port or "" for none
	local got
	got=$(port_of "$1" || true)
	if [[ $got != "$2" ]]; then
		printf 'FAIL: got %q, want %q for: %s\n' "$got" "$2" "$1"
		failures=$((failures + 1))
	fi
}
expect_failure() { # line, wanted reason or "" for none
	local got
	got=$(failure_of "$1" || true)
	if [[ $got != "$2" ]]; then
		printf 'FAIL: failure_of got %q, want %q for: %s\n' "$got" "$2" "$1"
		failures=$((failures + 1))
	fi
}

info='2000-01-01T00:00:00.000000+00:00 | proton.vpn.platform/port_forwarding.rs:240 | INFO |'
error='2000-01-01T00:00:00.000000+00:00 | proton.vpn.platform/listener.rs:23 | ERROR |'
answer="$info Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 1, internal_port: 45600, external_port: 45600, lifetime_seconds: 60 }"
request="$info Sending Request { version: 0, operation: 2, reserved: 0, internal_port: 0, external_port: 0, lifetime_seconds: 60 } attempt 0"

expect "$answer" 45600
expect "$info Receiving Response { version: 0, operation: 130, response_code: 3, gateway_epoch_seconds: 1, internal_port: 0, external_port: 0, lifetime_seconds: 0 }" ""
expect "$info Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 1, internal_port: 0, external_port: 0, lifetime_seconds: 60 }" ""
expect "$request" ""
expect "$info Hit timeout, retrying with longer timeout 20s" ""
expect "$info Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 1, internal_port: 70000, external_port: 70000, lifetime_seconds: 60 }" ""
expect "$info Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 1, internal_port: 45600, external_port: 45600, lifetime_seconds: 0 }" ""
expect "$info Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 1, internal_port: 089, external_port: 089, lifetime_seconds: 60 }" 89

expect_failure "$error Port forwarding request failed.: Port Forwarding: Exhausted maximum retries" "Port Forwarding: Exhausted maximum retries"
expect_failure "$error Port forwarding request failed" "no reason given"
expect_failure "$info Port forwarding request failed to parse response" ""
expect_failure "$info Hit timeout, retrying with longer timeout 80s" ""
expect_failure "$answer" ""
expect_failure "$request" ""
expect "$error Port forwarding request failed.: Port Forwarding: Exhausted maximum retries" ""

if ((failures)); then
	exit 1
fi
echo "port_of, failure_of: all cases pass"
