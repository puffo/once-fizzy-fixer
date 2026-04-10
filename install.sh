#!/bin/bash
#
# once-fizzy-fixer installer
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/puffo/once-fizzy-fixer/main/install.sh | sudo bash
#   curl -fsSL https://raw.githubusercontent.com/puffo/once-fizzy-fixer/main/install.sh | sudo bash -s uninstall
#
set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/puffo/once-fizzy-fixer/main"
SCRIPT_DEST="/usr/local/bin/fizzy-sw-patch.sh"
SERVICE_DEST="/etc/systemd/system/fizzy-sw-watcher.service"
SERVICE_NAME="fizzy-sw-watcher.service"

ACTION="${1:-install}"

require_root() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "This script must be run as root (use sudo)" >&2
    exit 1
  fi
}

require_systemd() {
  if ! command -v systemctl > /dev/null 2>&1; then
    echo "systemd is required but not found" >&2
    exit 1
  fi
}

require_docker() {
  if ! command -v docker > /dev/null 2>&1; then
    echo "docker is required but not found" >&2
    exit 1
  fi
}

install() {
  echo "Installing once-fizzy-fixer"

  echo "Downloading fizzy-sw-patch.sh to $SCRIPT_DEST"
  curl -fsSL "$REPO_RAW/fizzy-sw-patch.sh" -o "$SCRIPT_DEST"
  chmod +x "$SCRIPT_DEST"

  echo "Downloading systemd unit to $SERVICE_DEST"
  curl -fsSL "$REPO_RAW/fizzy-sw-watcher.service" -o "$SERVICE_DEST"

  echo "Reloading systemd"
  systemctl daemon-reload

  echo "Enabling and starting $SERVICE_NAME"
  systemctl enable --now "$SERVICE_NAME"

  echo "Applying patch to the currently running container"
  "$SCRIPT_DEST" || true

  echo
  echo "Installation complete."
  echo "Check status with: sudo systemctl status $SERVICE_NAME"
  echo "View logs with:    sudo journalctl -u $SERVICE_NAME -f"
}

uninstall() {
  echo "Uninstalling once-fizzy-fixer"

  if systemctl list-unit-files | grep -q "^$SERVICE_NAME"; then
    echo "Stopping and disabling $SERVICE_NAME"
    systemctl disable --now "$SERVICE_NAME" || true
  fi

  if [ -f "$SERVICE_DEST" ]; then
    echo "Removing $SERVICE_DEST"
    rm -f "$SERVICE_DEST"
  fi

  if [ -f "$SCRIPT_DEST" ]; then
    echo "Removing $SCRIPT_DEST"
    rm -f "$SCRIPT_DEST"
  fi

  echo "Reloading systemd"
  systemctl daemon-reload

  echo
  echo "Uninstall complete."
  echo "Note: the Fizzy container will remain patched until its next update by Once."
}

require_root
require_systemd
require_docker

case "$ACTION" in
  install)
    install
    ;;
  uninstall)
    uninstall
    ;;
  *)
    echo "Unknown action: $ACTION" >&2
    echo "Usage: $0 [install|uninstall]" >&2
    exit 1
    ;;
esac
