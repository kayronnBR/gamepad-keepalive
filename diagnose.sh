#!/usr/bin/env bash
# Ajuda a decidir se o problema é o "loop por ociosidade" que este projeto resolve.
set -uo pipefail

DURATION="${1:-12}"

echo "== Sistema =="
if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  echo "${PRETTY_NAME:-desconhecido} | kernel $(uname -r)"
fi

echo
echo "== USB (dispositivos que parecem controle) =="
lsusb 2>/dev/null | grep -iE 'game|controller|pad|xbox|playstation|3537|045e|054c|25b9|0079' \
  || echo "(nenhum óbvio — use 'lsusb' e procure seu controle)"

echo
echo "== Economia de energia USB =="
printf 'usbcore.autosuspend = '
cat /sys/module/usbcore/parameters/autosuspend 2>/dev/null || echo "(indisponível)"
for f in /sys/bus/usb/devices/*/power/control; do
  [[ -r $f ]] || continue
  printf '%s = %s\n' "$(basename "$(dirname "$f")")" "$(cat "$f")"
done

echo
echo "== Monitorando mudanças no USB por ${DURATION}s =="
prev="$(lsusb 2>/dev/null | grep -v 'root hub')"
changes=0
for ((i=0; i<DURATION; i++)); do
  sleep 1
  cur="$(lsusb 2>/dev/null | grep -v 'root hub')"
  if [[ "$cur" != "$prev" ]]; then
    echo "[$(date '+%T')] mudança detectada:"
    diff <(printf '%s\n' "$prev" | sort) <(printf '%s\n' "$cur" | sort) \
      | grep -E '^[<>]' | sed 's/^/  /' || true
    changes=$((changes + 1))
    prev="$cur"
  fi
done

echo
if (( changes >= 2 )); then
  echo "RESULTADO: loop de conectar/desconectar confirmado ($changes mudanças)."
  echo "Se o controle fica estável com Steam/Heroic/jogo aberto, este projeto resolve."
else
  echo "RESULTADO: não detectei loop repetido ($changes mudanças)."
  echo "Se mesmo assim você vê o problema, tente: sudo dmesg -w (procure 'USB disconnect')."
  echo "Causas comuns que este projeto NÃO resolve: cabo/porta, Bluetooth, firmware antigo,"
  echo "permissões udev, driver xpad/xone, Steam Input e problemas de fonte."
fi
