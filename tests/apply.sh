#!/usr/bin/env bash
# Checks apply against a stand-in curl: what it logs, what it sends, and what it repeats.
set -euo pipefail
# shellcheck source=proton-qbit-port
source "$(dirname "$0")/../proton-qbit-port"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
QBIT_API_KEY_FILE=$work/key
echo "test-key" >"$QBIT_API_KEY_FILE"

# The stand-in answers a preferences read with $FAKE_PORT, records what a write sends, and
# fails when $FAKE_FAIL names the method.
mkdir "$work/bin"
cat >"$work/bin/curl" <<'STUB_END'
#!/usr/bin/env bash
cat >"$FAKE_DIR/config"
method= data=
while (($#)); do
	case $1 in
	-X) method=$2; shift ;;
	--data-urlencode) data=$2; shift ;;
	esac
	shift
done
[[ ${FAKE_FAIL:-} == "$method" ]] && exit 22
if [[ $method == GET ]]; then
	printf '{"listen_port":%s}\n' "$FAKE_PORT"
else
	echo "$data" >>"$FAKE_DIR/sent"
fi
STUB_END
chmod +x "$work/bin/curl"
PATH=$work/bin:$PATH
export FAKE_DIR=$work FAKE_PORT FAKE_FAIL

failures=0
check() { # description, wanted, got
	if [[ $3 != "$2" ]]; then
		printf 'FAIL %s: got %q, want %q\n' "$1" "$3" "$2"
		failures=$((failures + 1))
	fi
}
sent() { cat "$work/sent" 2>/dev/null || true; }

FAKE_PORT=45600 FAKE_FAIL=
check "in sync" "in sync at 45600" "$(apply 45600)"
last_note="in sync at 45600"
check "in sync again is quiet" "" "$(apply 45600)"
check "nothing sent while in sync" "" "$(sent)"

check "a new port is set" "listen port 45600 → 45601" "$(apply 45601)"
check "the new port is sent" 'json={"listen_port":45601}' "$(sent)"
check "the key goes to curl on stdin" 'header = "Authorization: Bearer test-key"' "$(cat "$work/config")"

rm -f "$work/sent"
DRY_RUN=1
check "a dry run only logs" "would set listen port 45600 → 45602" "$(apply 45602)"
check "a dry run sends nothing" "" "$(sent)"
DRY_RUN=0

FAKE_FAIL=GET last_note=
check "qBittorrent down" "warning: cannot read qBittorrent's listen port at $QBIT_URL; retrying every minute" "$(apply 45600)"
last_note="warning: cannot read qBittorrent's listen port at $QBIT_URL; retrying every minute"
check "still down is quiet" "" "$(apply 45600)"
FAKE_FAIL=
check "recovery is logged" "in sync at 45600" "$(apply 45600)"

FAKE_FAIL=POST last_note=
check "a refused write" "warning: could not set listen port 45603; retrying with the next answer" "$(apply 45603)"

if ((failures)); then
	exit 1
fi
echo "apply: all cases pass"
