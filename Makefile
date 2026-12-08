# Fixed, not PREFIX: the unit starts the script from this path.
BIN_DIR := $(HOME)/.local/bin
UNIT_DIR := $(HOME)/.config/systemd/user
CONF_DIR := $(HOME)/.config/proton-qbit-port

.PHONY: install uninstall lint test

## install: the script, the user unit, and an env file to edit (kept if it exists); a
## running service restarts on the new version
install:
	install -Dm755 proton-qbit-port $(BIN_DIR)/proton-qbit-port
	install -Dm644 proton-qbit-port.service $(UNIT_DIR)/proton-qbit-port.service
	install -dm700 $(CONF_DIR)
	test -e $(CONF_DIR)/env || install -m600 env.example $(CONF_DIR)/env
	systemctl --user daemon-reload
	systemctl --user try-restart proton-qbit-port

## uninstall: stop the service and remove what install put in place, settings and key kept
uninstall:
	-systemctl --user disable --now proton-qbit-port
	rm -f $(BIN_DIR)/proton-qbit-port $(UNIT_DIR)/proton-qbit-port.service
	systemctl --user daemon-reload

lint:
	shellcheck -x proton-qbit-port tests/*.sh

test:
	bash tests/port_of.sh
	bash tests/apply.sh
	bash tests/loop.sh
