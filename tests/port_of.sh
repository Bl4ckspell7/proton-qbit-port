#!/usr/bin/env bash
# Checks which Proton log lines yield a forwarded port.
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

prefix='2026-12-08T12:55:23.318210+00:00 | proton.vpn.platform/port_forwarding.rs:240 | INFO |'
expect "$prefix Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 85412, internal_port: 45600, external_port: 45600, lifetime_seconds: 60 }" 45600
expect "$prefix Receiving Response { version: 0, operation: 130, response_code: 3, gateway_epoch_seconds: 85412, internal_port: 0, external_port: 0, lifetime_seconds: 0 }" ""
expect "$prefix Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 85412, internal_port: 0, external_port: 0, lifetime_seconds: 60 }" ""
expect "$prefix Sending Request { version: 0, operation: 2, reserved: 0, internal_port: 0, external_port: 0, lifetime_seconds: 60 } attempt 0" ""
expect "$prefix Hit timeout, retrying with longer timeout 20s" ""
expect "$prefix Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 85412, internal_port: 70000, external_port: 70000, lifetime_seconds: 60 }" ""
expect "$prefix Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 85412, internal_port: 45600, external_port: 45600, lifetime_seconds: 0 }" ""
expect "$prefix Receiving Response { version: 0, operation: 130, response_code: 0, gateway_epoch_seconds: 85412, internal_port: 089, external_port: 089, lifetime_seconds: 60 }" 89

if ((failures)); then
	exit 1
fi
echo "port_of: all cases pass"
