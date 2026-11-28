#!/usr/bin/env bash
# Instala o gamepad-keepalive para o usuário atual (sem sudo).
set -euo pipefail

SRC="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin/gamepad-keepalive.sh"
UNIT_DIR="$HOME/.config/systemd/user"
UNIT="$UNIT_DIR/gamepad-keepalive.service"

if ! command -v systemctl >/dev/null 2>&1; then
  echo "Aviso: systemctl não encontrado. O script foi instalado, mas rode manualmente:"
  echo "  $BIN -v"
  exit 0
fi

install -Dm755 "$SRC/gamepad-keepalive.sh" "$BIN"
install -Dm644 "$SRC/gamepad-keepalive.service" "$UNIT"

systemctl --user daemon-reload
systemctl --user enable --now gamepad-keepalive.service

echo "Instalado e ativado."
systemctl --user --no-pager status gamepad-keepalive.service | head -n 12 || true
echo
echo "Verifique com: systemctl --user status gamepad-keepalive.service"
echo "Logs:           journalctl --user -u gamepad-keepalive.service -f"
