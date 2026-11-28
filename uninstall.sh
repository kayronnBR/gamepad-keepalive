#!/usr/bin/env bash
# Remove o gamepad-keepalive do usuário atual.
set -uo pipefail

BIN="$HOME/.local/bin/gamepad-keepalive.sh"
UNIT="$HOME/.config/systemd/user/gamepad-keepalive.service"

if command -v systemctl >/dev/null 2>&1; then
  systemctl --user disable --now gamepad-keepalive.service 2>/dev/null || true
fi

rm -f "$BIN" "$UNIT"
rm -f "$HOME/.config/systemd/user/default.target.wants/gamepad-keepalive.service"

if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload 2>/dev/null || true
fi

echo "Removido."
