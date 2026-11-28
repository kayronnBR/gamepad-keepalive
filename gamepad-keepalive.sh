#!/usr/bin/env bash
# gamepad-keepalive
# Mantém os nós de entrada (/dev/input/eventN) dos gamepads abertos e sendo lidos.
# Alguns firmwares se reenumera no USB quando nenhum processo lê o dispositivo;
# Steam/Heroic fazem isso naturalmente, este daemon faz o mesmo sem fazer grab.
# Funciona para qualquer controle que apareça como joystick/gamepad no evdev.

set -u

VERSION="1.0.0"
INTERVAL="${GAMEPAD_KEEPALIVE_INTERVAL:-1}"
VERBOSE="${GAMEPAD_KEEPALIVE_VERBOSE:-0}"
INCLUDE="${GAMEPAD_KEEPALIVE_INCLUDE:-}"
EXCLUDE="${GAMEPAD_KEEPALIVE_EXCLUDE:-}"

usage() {
  cat <<'EOF'
Uso: gamepad-keepalive [opções]

Opções:
  -h, --help          mostra esta ajuda
  -V, --version       mostra a versão
  -v, --verbose       loga cada dispositivo monitorado
  -i, --interval N    intervalo de varredura em segundos (padrão: 1)

Variáveis de ambiente:
  GAMEPAD_KEEPALIVE_INTERVAL   mesmo que --interval
  GAMEPAD_KEEPALIVE_VERBOSE    1 para logs
  GAMEPAD_KEEPALIVE_INCLUDE    regex: só monitora dispositivos que casam
  GAMEPAD_KEEPALIVE_EXCLUDE    regex: ignora dispositivos que casam
                               (as regex casam contra "VVVV:PPPP Nome")

Exemplo:
  GAMEPAD_KEEPALIVE_VERBOSE=1 gamepad-keepalive -v
  GAMEPAD_KEEPALIVE_EXCLUDE='3537:1093' gamepad-keepalive
EOF
}

while (( $# )); do
  case "$1" in
    -h|--help)    usage; exit 0 ;;
    -V|--version) printf '%s\n' "$VERSION"; exit 0 ;;
    -v|--verbose) VERBOSE=1; shift ;;
    -i|--interval)
      INTERVAL="${2:-}"
      [[ $INTERVAL =~ ^[0-9]+([.][0-9]+)?$ ]] || { echo "intervalo inválido: $INTERVAL" >&2; exit 2; }
      shift 2 ;;
    *) echo "opção desconhecida: $1" >&2; usage >&2; exit 2 ;;
  esac
done

log() {
  if (( VERBOSE )); then
    printf '%s %s\n' "$(date '+%T')" "$*"
  fi
}

# Descobre gamepads em /proc/bus/input/devices e imprime:
# /dev/input/eventN|VID|PID|Nome
discover() {
  awk '
    /^I: / {
      vid=""; pid=""; name=""; handlers=""; has_js=0
      for (i=1; i<=NF; i++) {
        if ($i ~ /^Vendor=/)  vid = substr($i, 8)
        if ($i ~ /^Product=/) pid = substr($i, 9)
      }
    }
    /^N: Name=/ {
      name=$0; sub(/^N: Name="/, "", name); sub(/"$/, "", name)
    }
    /^H: Handlers=/ {
      handlers=$0; sub(/^H: Handlers=/, "", handlers)
      n = split(handlers, a, / +/)
      for (i=1; i<=n; i++) if (a[i] ~ /^js[0-9]+$/) has_js=1

      low = tolower(name)
      is_pad = 0
      if (has_js) is_pad = 1
      if (low ~ /(gamepad|joystick|x-box|xbox|playstation|dualshock|dualsense|switch pro|controller)/) is_pad = 1
      # A interface secundária de alguns controles aparece como teclado/mouse.
      if (low ~ /(keyboard|mouse)/ && !has_js) is_pad = 0
      if (!is_pad) next

      for (i=1; i<=n; i++) {
        if (a[i] ~ /^event[0-9]+$/) {
          printf "%s|%s|%s|%s\n", "/dev/input/" a[i], vid, pid, name
        }
      }
    }
  ' /proc/bus/input/devices 2>/dev/null | sort -u
}

allowed() {
  local key="$1:$2 $3"
  if [[ -n $INCLUDE && ! $key =~ $INCLUDE ]]; then
    return 1
  fi
  if [[ -n $EXCLUDE && $key =~ $EXCLUDE ]]; then
    return 1
  fi
  return 0
}

declare -A PID=()
declare -A META=()

cleanup() {
  local p
  for p in "${PID[@]}"; do
    kill "$p" 2>/dev/null || true
  done
  exit 0
}
trap cleanup INT TERM

log "gamepad-keepalive $VERSION iniciado (intervalo ${INTERVAL}s)"

while :; do
  declare -A seen=()

  while IFS='|' read -r dev vid pid name; do
    [[ -n $dev ]] || continue
    seen[$dev]=1

    allowed "$vid" "$pid" "$name" || continue

    if [[ -n ${PID[$dev]:-} ]] && kill -0 "${PID[$dev]}" 2>/dev/null; then
      continue
    fi

    if ! : < "$dev" 2>/dev/null; then
      log "sem acesso a $dev ($vid:$pid $name) — verifique permissões"
      continue
    fi

    cat "$dev" >/dev/null 2>/dev/null &
    PID[$dev]=$!
    META[$dev]="$vid:$pid $name"
    log "monitorando $dev (${META[$dev]})"
  done < <(discover)

  for dev in "${!PID[@]}"; do
    if [[ -z ${seen[$dev]:-} ]] || ! kill -0 "${PID[$dev]}" 2>/dev/null; then
      log "parando $dev (${META[$dev]:-})"
      kill "${PID[$dev]}" 2>/dev/null || true
      unset 'PID[$dev]' 'META[$dev]'
    fi
  done

  sleep "$INTERVAL"
done
