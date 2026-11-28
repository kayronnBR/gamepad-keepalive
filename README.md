# gamepad-keepalive

Evita que controles que "dormem" quando ociosos fiquem **conectando e desconectando sem parar no Linux**.

[English version](README.en.md)

## O problema

Alguns controles (principalmente GameSir, mas não só) se reenumeram no barramento USB quando nenhum processo está lendo o dispositivo de entrada. O sintoma é clássico:

- com o controle parado, ele conecta/desconecta a cada poucos segundos (`USB disconnect` + `new full-speed USB device` no `dmesg`);
- ao abrir Steam, Heroic ou qualquer jogo que use o controle, **o loop para** e ele fica conectado.

Isso acontece porque esses apps mantêm um descritor do `/dev/input/eventN` aberto e lendo. O firmware entende "host ativo" e não se reenumera.

Este projeto faz exatamente isso, de forma genérica e sem interfira nos jogos: um daemon pequeno que abre os nós `event` de todos os gamepads e descarta os eventos lidos. **Não faz `EVIOCGRAB`**, então Steam, Heroic, SDL, Wine e jogos continuam recebendo os eventos normalmente.

## Quando isso resolve

Use o diagnóstico e confira se **todos** os pontos batem:

```bash
./diagnose.sh 12
```

- [ ] `lsusb` mostra o número do device mudando sozinho (ex.: `Device 082` → `083` → `084`).
- [ ] `sudo dmesg -w` mostra `USB disconnect` seguido de `new ... USB device` repetindo.
- [ ] O controle fica estável com Steam/Heroic/jogo aberto.
- [ ] `cat /sys/module/usbcore/parameters/autosuspend` já é `-1` e `power/control` já é `on`.
- [ ] O controle aparece como joystick/gamepad em `/proc/bus/input/devices` (`js0`, `eventN`).

## Quando NÃO resolve

Este é um contorno para o comportamento de firmware acima. Não corrige:

- cabo, hub ou porta USB com problema;
- pareamento/interferência Bluetooth;
- firmware antigo que precisa ser atualizado pelo app do fabricante;
- `xpad`/`xone` não suportando o modelo;
- permissões udev (o usuário não consegue ler `/dev/input/eventN`);
- Steam Input "segurando" o controle longe dos jogos;
- fonte de alimentação instável.

## Instalação

Sem sudo, para o usuário atual:

```bash
git clone https://github.com/kayronnBR/gamepad-keepalive.git
cd gamepad-keepalive
chmod +x install.sh uninstall.sh diagnose.sh
./install.sh
```

O `install.sh` copia o script para `~/.local/bin/gamepad-keepalive.sh`, instala o serviço em `~/.config/systemd/user/`, recarrega o systemd e já habilita/inicia.

Se você não usa systemd, rode direto:

```bash
./gamepad-keepalive.sh -v
```

## Uso

```bash
gamepad-keepalive.sh -v              # mostra quais devices está monitorando
gamepad-keepalive.sh -i 0.5          # varredura a cada 0,5s
gamepad-keepalive.sh -V              # versão
```

Filtros opcionais por VID:PID ou nome (as regex casam contra `"VVVV:PPPP Nome"`):

```bash
GAMEPAD_KEEPALIVE_INCLUDE='3537:' gamepad-keepalive.sh -v
GAMEPAD_KEEPALIVE_EXCLUDE='045e:028e' gamepad-keepalive.sh
```

Serviço:

```bash
systemctl --user status  gamepad-keepalive.service
journalctl --user -u gamepad-keepalive.service -f
```

## Como funciona

A cada intervalo (1s por padrão) o script lê `/proc/bus/input/devices`, encontra os `eventN` que são gamepad/joystick e mantém um `cat "$dev" > /dev/null` para cada um. Se o controle desconecta e volta com outro número de `event`, o descritor antigo morre e um novo é aberto automaticamente.

Dependências: `bash` 4+, `awk`, `cat`, `sort`, `date`. Não instala módulo de kernel, não mexe em udev, não desliga autosuspend e não faz network. Os dados de input são lidos e descartados; nada é enviado para lugar algum.

## Desinstalar

```bash
./uninstall.sh
```

## Licença

MIT — veja [LICENSE](LICENSE).
