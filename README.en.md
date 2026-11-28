# gamepad-keepalive

Stop Linux gamepads that "sleep" when idle from endlessly connecting and disconnecting.

[Versão em português](README.md)

## The problem

Some controllers (GameSir in particular, but not only) re-enumerate on the USB bus when no process is reading their input device. The telltale signs:

- while idle, the controller reconnects every few seconds (`USB disconnect` + `new full-speed USB device` in `dmesg`);
- opening Steam, Heroic or any game that uses the controller **stops the loop**.

Those apps keep a file descriptor on `/dev/input/eventN` open and read from it. The firmware interprets that as an active host and stops re-enumerating.

This project does the same thing generically, without interfering with games: a tiny daemon opens every gamepad `event` node and discards the events. It does **not** use `EVIOCGRAB`, so Steam, Heroic, SDL, Wine and games keep receiving input normally.

## When it applies

Run the diagnostic and check that **all** of these hold:

```bash
./diagnose.sh 12
```

- [ ] `lsusb` shows the USB device number changing on its own (e.g. `Device 082` → `083` → `084`).
- [ ] `sudo dmesg -w` shows repeating `USB disconnect` followed by `new ... USB device`.
- [ ] The controller stays connected with Steam/Heroic/a game open.
- [ ] `cat /sys/module/usbcore/parameters/autosuspend` is already `-1` and `power/control` is already `on`.
- [ ] The controller shows up as a joystick/gamepad in `/proc/bus/input/devices` (`js0`, `eventN`).

## When it does NOT apply

This is a workaround for that specific firmware behaviour. It does not fix:

- bad cable, hub or USB port;
- Bluetooth pairing/interference issues;
- outdated firmware that needs the vendor's updater;
- `xpad`/`xone` lacking support for the model;
- udev permissions (user cannot read `/dev/input/eventN`);
- Steam Input capturing the pad away from games;
- unstable power supply.

## Install

No sudo needed, installs for the current user:

```bash
git clone https://github.com/kayronnBR/gamepad-keepalive.git
cd gamepad-keepalive
chmod +x install.sh uninstall.sh diagnose.sh
./install.sh
```

It copies the script to `~/.local/bin/gamepad-keepalive.sh`, installs the unit in `~/.config/systemd/user/`, reloads systemd and enables/starts it.

Without systemd, just run:

```bash
./gamepad-keepalive.sh -v
```

## Usage

```bash
gamepad-keepalive.sh -v              # log monitored devices
gamepad-keepalive.sh -i 0.5          # scan every 0.5s
gamepad-keepalive.sh -V              # version
```

Optional filters by VID:PID or name (regexes are matched against `"VVVV:PPPP Name"`):

```bash
GAMEPAD_KEEPALIVE_INCLUDE='3537:' gamepad-keepalive.sh -v
GAMEPAD_KEEPALIVE_EXCLUDE='045e:028e' gamepad-keepalive.sh
```

Service:

```bash
systemctl --user status  gamepad-keepalive.service
journalctl --user -u gamepad-keepalive.service -f
```

## How it works

Every interval (1s by default) the script parses `/proc/bus/input/devices`, finds the `eventN` nodes that are gamepads/joysticks and keeps one `cat "$dev" > /dev/null` per node. If the controller disconnects and comes back as a different `event` number, the old descriptor dies and a new one is opened automatically.

Requirements: `bash` 4+, `awk`, `cat`, `sort`, `date`. No kernel module, no udev changes, no autosuspend changes, no network. Input data is read and discarded; nothing is sent anywhere.

## Uninstall

```bash
./uninstall.sh
```

## License

MIT — see [LICENSE](LICENSE).
