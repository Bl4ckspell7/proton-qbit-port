# proton-qbit-port

Keeps qBittorrent's listen port on the port Proton VPN forwards.

Proton VPN gives each connection one forwarded port, and a new one after every reconnect.
qBittorrent has to listen on exactly that port, or no peer can connect in: it still
downloads, but uploads mostly to peers it reaches itself, and seeds far less. This small
user service follows the Proton VPN app's log and sets qBittorrent's listen port through its
WebUI API whenever the two differ.

## How it works

With port forwarding on, the Proton VPN app for Linux renews the forward every 60 seconds
over NAT-PMP and logs each answer from the gateway:

```
… port_forwarding.rs:240 | INFO | Receiving Response { …, response_code: 0, …, external_port: 45600, lifetime_seconds: 60 }
```

`proton-qbit-port` follows that log (`tail -F`, across rotation). For each successful answer it
reads qBittorrent's listen port and, if it differs, sets it. Checking every minute also
repairs a port changed by hand and catches up after qBittorrent was down. It renews nothing
itself: the app keeps the forward alive.

- At start it applies the newest answer only if it is under two minutes old, so a lapsed
  forward from an earlier session is never set.
- It notes at once when the app logs that it lost the forward. That is usually brief: the
  app retries every minute and mostly gets the same port back, and the next answer logs
  `in sync`. Only a loss that lasts two minutes is a warning, and only then is reconnecting
  the VPN worth it, since a reconnect brings a new port.
- It warns when no answer has arrived for five minutes: the VPN is down, port forwarding is
  off, or an app update changed the log's wording, which this depends on.
- Each message is logged once per state, so hours in sync, or with qBittorrent down, do not
  fill the journal.

## Requirements

- The Proton VPN app for Linux, connected with port forwarding on.
- qBittorrent 5.2 or later with the WebUI enabled and an API key.
- bash, curl, jq and GNU coreutils.

## Install

```sh
make install                      # script, systemd user unit, ~/.config/proton-qbit-port/env
$EDITOR ~/.config/proton-qbit-port/env
install -m 600 /dev/stdin ~/.config/proton-qbit-port/api-key   # paste the API key, then Ctrl-D
systemctl --user enable --now proton-qbit-port
journalctl --user -u proton-qbit-port -f
```

`DRY_RUN=1` in the env file logs what would change without changing anything. `make install`
again restarts a running service on the new version; `make uninstall` removes the script and
the unit, and keeps the settings and the key.

## Settings

| Variable | Default | |
|---|---|---|
| `QBIT_URL` | `http://localhost:8080` | qBittorrent's WebUI |
| `QBIT_CA` | system trust store | certificate to check a self-signed WebUI against |
| `QBIT_API_KEY_FILE` | `~/.config/proton-qbit-port/api-key` | file holding the API key |
| `PROTON_LOG` | `~/.cache/Proton/VPN/logs/vpn-app.log` | the Proton VPN app's log |
| `DRY_RUN` | `0` | `1` logs and changes nothing |

The key is passed to curl on stdin, never on a command line.

## Development

`make lint` runs shellcheck, `make test` the parser, `apply` and loop tests; the last two run
against a stand-in curl.

## License

GPL-3.0-only. See [LICENSE](LICENSE).
