# Análise técnica — Omarchy Keyboard Manager

> Levantamento feito no ambiente de referência (Omarchy 4.6.1, Hyprland 0.57.2,
> Quickshell 0.3.2, kernel 7.3.6-17-omarchy, Logitech K380s via Bluetooth).
> Nenhuma implementação deve começar antes da revisão deste documento.

## 1. Arquitetura oficial de plugins do Omarchy

Um plugin é uma **pasta de QML** descoberta pelo shell:

- Terceiros: `~/.config/omarchy/plugins/<plugin-id>/`
- Nativos: `/usr/share/omarchy/shell/plugins/...`

O contrato é o `manifest.json` (`schemaVersion: 1`) com `id`, `name`, `version`,
`author`, `description`, `kinds` e `entryPoints`. Tipos existentes
(`kinds`): `bar-widget`, `panel`, `overlay`, `menu`, `service`, `bar`
(um plugin pode combinar vários, ex.: `service,bar-widget,panel`).

Fatos relevantes:

- O plugin roda **dentro do processo `omarchy-shell`** (Quickshell), sem sandbox.
  Salvar qualquer arquivo da pasta recarrega o plugin; `omarchy-shell shell reloadPlugins` força.
- A comunicação com o shell é por IPC: `omarchy-shell <target> <method> [args]`
  (ex.: `omarchy-shell shell toggle omarchy.emojis`).
- A base `qs.Ui.Panel` (com `ipcTarget`, `open()/close()/toggle()`) e
  `qs.Ui.KeyboardPanel` cobrem painéis dirigidos por teclado; `PopupCard`
  cobre popups de widgets da barra.
- Um painel é summonado por `omarchy-shell shell toggle <id-do-plugin>`.
- Idiomas: `Commons.Translations` lendo catálogos JSON em `i18n/<lang>.json`
  (o Omarchy tem 50 idiomas; `pt-BR` é o do usuário).
- Validação e inspeção: `omarchy plugin validate <dir>` e
  `omarchy agent look plugin <dir>`.

**Conclusão:** o Keyboard Manager será um plugin de tipo `panel`
(opcionalmente com `bar-widget` para abrir pela barra). O frontend é QML
Quickshell; trabalho que o QML não faz (ler evdev/hidraw, escrever configs,
backup) vai para **helpers de processo** invocados via `Quickshell.Io.Process`,
padrão já usado por plugins de terceiros (ex.: `xarishark.language-input` usa
backend Python a partir do `Panel.qml`).

## 2. Plugins de layout/atalhos existentes

Encontrados e avaliados:

| Plugin | Foco | Limite em relação ao nosso objetivo |
|---|---|---|
| OmaKeybinds | editor/visualizador de atalhos do Hyprland | centrado em atalhos globais |
| Keysmith (XenoUniv3rse e Ahmed-Sinkeat) | CRUD de atalhos em `bindings.lua` | idem |
| omarchy-keybindings (Firstp1ck) | editor de keybinds com categorias | idem |
| keymap (Omahub), shortcut-visualizer, keybinds-plugin (meviusisback), hyper | busca/edição/visualização de atalhos | idem |
| xarishark.language-input | layouts de teclado e idioma | não trata teclas especiais por dispositivo |

**Conclusão:** todos tratam *atalhos globais*. Nenhum é **centrado no
dispositivo** (perfil por modelo, mapa físico, teclas especiais, Fn,
diagnóstico de eventos, remapeamento específico do teclado). Esse é o
diferencial do projeto, e há espaço real.

## 3. Identificação de dispositivos Logitech no ambiente

Dados observados do K380s conectado:

```
/proc/bus/input/devices : Bus=0005 Vendor=046d Product=b377  Name="Pebble K380s"
                          Uniq=aa:bb:cc:dd:ee:ff   Handlers=event11
/sys/.../0005:046D:B377.0002 : driver=hid-vivaldi, hidraw1 + input16
udevadm : ID_BUS=bluetooth, ID_INPUT_KEYBOARD=1, LIBINPUT_DEVICE_GROUP=5/46d/b377:11:22:33:44:55:66
hyprctl devices : teclado "pebble-k380s"
/dev/input/by-id/ : sem symlink para o teclado BT
```

**Estratégia de identificação:** usar atributos do sysfs/udev
(`vendor:product` = `046d:b377`, `uniq` = MAC, transporte, nome), nunca
`/dev/input/by-id` (ausente em Bluetooth). O perfil de modelo é chaveado por
`vendor:product`; a instância por `uniq`/transporte. O nome que o Hyprland usa
(`pebble-k380s`) é a chave para binds por dispositivo.

## 4. Como as teclas Emoji, Ditado e Captura são expostas ao Linux

Evidências coletadas:

- **Report descriptor** do K380s: teclado padrão (página 0x07) + consumer control
  (página 0x0C) + coleção vendor-defined `0xff43`, report ID `0x11` (formato
  HID++ 2.0 longo).
- **Capacidades evdev** (`/proc/bus/input/devices`) incluem, além do teclado
  completo: `KEY_MICMUTE`, `KEY_PLAYPAUSE`, `KEY_VOLUMEUP/DOWN`, e os códigos
  altos `KEY_KBD_LAYOUT_NEXT (584)`, `KEY_EMOJI_PICKER (585)`,
  `KEY_DICTATE (586)`, `KEY_DO_NOT_DISTURB (591)`, `KEY_CONTROLPANEL (579)`.
  Esses códigos são anunciados pelo driver `hid-vivaldi` (Logitech Vivaldi /
  linha ChromeOS), não necessariamente emitidos pelo firmware.
- `function_row_physmap` = `C0000` × 12 → o driver não recebe mapa especial da
  fileira de funções.
- **Hipótese forte (a confirmar por captura):** o firmware do K380s emula os
  atalhos do Windows para essas teclas:
  - Emoji → `Super + .` (no Windows: Win+.)
  - Ditado → `Super + H` (no Windows: Win+H) — explica o `H` digitado quando
    nada consome o `Super`
  - Captura → `Super + Shift + S` (Win+Shift+S) — já confirmado na prática
  - Evidências: (a) o `bindings.lua` padrão do Omarchy cita exatamente
    `SUPER + H` e `SUPER + PERIOD` como exemplos para teclados Logitech MX Keys;
    (b) `SUPER + H` e `SUPER + PERIOD` não têm binding padrão hoje, por isso a
    tecla Emoji "não faz nada" e o Ditado digita `H`; (c) a Captura funciona com
    o rebind de `SUPER + SHIFT + S` já aplicado pelo usuário.
- A confirmação exige **captura de eventos ao vivo** (seção Diagnostics do
  plugin, com `wev`/evdev) e pressão física das teclas pelo usuário.

## 5. Stack investigada (Solaar, HID++, evdev, libinput, udev, XKB, BlueZ, Hyprland)

| Camada | Papel | O que permite no K380s |
|---|---|---|
| **HID++ (vendor 0xff43, hidraw1)** | protocolo proprietário da Logitech | listar features/controles, **divert (divert)** e **reprogramar** teclas via `REPROG_CONTROLS_V4 (0x1b04)` quando o firmware expõe os controles (ex.: `Voice Dictation 0x103`, `Open Emoji Panel 0x108`) |
| **Solaar** | cliente HID++ pronto | `solaar show` lista controles; settings de diversion; em **Wayland** as regras do Solaar não sintetizam teclas (sem X11) → usar Solaar para diversion/reprogramação e deixar a reemissão para o Hyprland/`wtype` |
| **evdev** (`/dev/input/event11`) | eventos crus por dispositivo | captura/diagnóstico e base para daemons tipo keyd |
| **libinput** | usado pelo Hyprland | sem remapeamento por dispositivo |
| **udev** | identidade e permissões | regra `uaccess` para hidraw (hoje `crw------- root`) e detecção |
| **XKB** | tradução evdev→keysym | global por layout (`br,us`); não diferencia dispositivo nem tecla física |
| **BlueZ** | transporte Bluetooth | pareamento; irrelevante para remapeamento |
| **Hyprland 0.57** | compositor | **binds por dispositivo** nativos (ver §6) |

Nota: o kernel 7.3.6 já contém o PID `b377` na tabela do `hid-logitech-hidpp`,
mas neste boot quem reivindicou o HID foi o `hid-vivaldi`. HID++ sobre hidraw
independe disso, mas exige permissão no `/dev/hidraw1`.

## 6. Remapeamento específico por dispositivo

Camadas possíveis, da mais para a menos específica:

1. **Reprogramação no firmware via HID++** (`REPROG_CONTROLS_V4`): persiste no
   teclado, não depende de daemon. Melhor opção quando o controle é
   reprogramável/divertável. Requer regra udev + cliente HID++.
2. **Binds por dispositivo do Hyprland 0.57**: `hl.bind(keys, dispatcher,
   { device = { inclusive = true, list = { "pebble-k380s" } } })`
   (tags via `hl.device({ name = ..., tags = ... })`). O `o.bind`/`o.rebind`
   do Omarchy repassa `options` para `hl.bind`, então funciona a partir do
   `bindings.lua`. Cobre qualquer tecla que chegue como keysym/combinação
   (o caso `Super + .`, `Super + H`, `Super + Shift + S`).
3. **Daemon evdev por dispositivo** (keyd com `[ids]`, kanata com
   `linux-dev`, interception-tools): necessário só se a tecla emitir algo que
   o Hyprland não veja ou precisar de transformação que o compositor não faz.
   Requer root/serviço; nada disso está instalado hoje.
4. **Bind global** (fallback): simples, mas afeta todos os teclados.

**Resolução para o caso `H`:** se a tecla Ditado envia `Super + H`, um bind
por dispositivo em `SUPER + H` resolve sem tocar na letra `H` isolada (o H
puro continua digitando). Se a captura mostrar que ela envia `H` puro, um
bind por dispositivo consumiria todo `H` daquele teclado — nesse caso a via
correta é HID++ (diversion) e, se o hardware não permitir, apresentar a
limitação.

## 7. Arquitetura proposta

```
~/.config/omarchy/plugins/io.github.machadoah.omarchy-plugin-tecla-do/
├── manifest.json          # kind: panel (MVP) [+ bar-widget opcional]
├── Panel.qml              # UI Omarchy (Panel + KeyboardPanel)
├── BarWidget.qml          # botão opcional na barra
├── components/
│   ├── KeyboardView.qml   # representação visual + teclas clicáveis
│   ├── KeyCap.qml
│   ├── KeyDetailSheet.qml  # comportamento atual + ações disponíveis
│   ├── DeviceList.qml
│   └── DiagnosticMonitor.qml
├── models/                # lógica de perfil (JS puro, testável)
│   ├── Profile.js
│   └── Keymap.js
├── profiles/              # dados, independentes da UI
│   ├── logitech-k380s.json
│   └── generic-us.json
├── backend/               # helpers de processo (Python stdlib)
│   ├── discover.py        # sysfs/udevadm → dispositivos
│   ├── capture.py         # evdev/wev → eventos (pkexec ou grupo input)
│   ├── hidpp.py           # HID++ sobre hidraw (quando autorizado)
│   ├── apply_bindings.py  # bloco gerenciado em bindings.lua + backup + reload
│   └── keyd.py            # opcional: config /etc/keyd (via pkexec)
├── i18n/{pt-BR,en}.json
└── README.md
```

Princípios:

- **Perfis são dados**: JSON por modelo com identificação, layout físico,
  teclas, funções primárias/secundárias (Fn), eventos HID conhecidos,
  compatibilidade e possibilidades de remapeamento. UI e backend apenas leem.
- **Overrides do usuário** ficam fora do plugin:
  `~/.config/omarchy/omarchy-plugin-tecla-do/` (perfis personalizados, backups).
- **Aplicação segura**: escrever apenas um bloco delimitado em `bindings.lua`
  (`-- >>> keyboard-manager >>>` … `-- <<< keyboard-manager <<<`), com backup
  prévio, validação (`hyprctl configerrors` após `hyprctl reload`) e rollback
  automático se o reload falhar.
- **Sem root por padrão**: binds são config de usuário. Root/pkexec só para
  regra udev do hidraw (HID++), leitura evdev do diagnóstico e keyd.
- **Fn**: alternar entre função primária/secundária apenas na visualização
  (o firmware decide o que a tecla envia); o plugin mostra o que cada modo
  enviaria.
- **Idiomas**: `pt-BR` (usuário) e `en` desde o início, via catálogos JSON.
- **Layout**: o mapa físico é US (K380s); o layout ativo do sistema é `br,us`.
  A visualização mostra o mapa físico e o painel de detalhe mostra o keysym
  resultante no layout ativo.

## 8. Segurança

- Backup antes de qualquer escrita (bindings.lua, /etc/keyd, config HID++).
- Validar antes de aplicar (sintaxe Lua + `hyprctl configerrors`).
- Rollback automático e manual.
- Detecção de conflito com binds existentes (globais e de outros plugins).
- Nunca sobrescrever conteúdo não gerenciado; só o bloco marcado.
- Sem root desnecessário; toda operação privilegiada passa por pkexec com
  mensagem clara.

## 9. MVP e critérios de aceitação

1. **Detecção e seleção do K380s** conectado: aparece em Devices com nome,
   modelo, transporte e conexão (event/hidraw). Aceite: lista correta e estável
   após reconectar; nenhum outro dispositivo aparece errado.
2. **Perfil data-driven do K380s** com layout físico US, fileira superior,
   Fn e funções nativas. Aceite: perfil validável por schema; UI não tem dados
   hardcoded.
3. **Representação visual interativa**: clicar numa tecla mostra keysym atual,
   evento cru, classificação (nativo / remapeável / limitado).
4. **Diagnóstico de eventos**: monitor ao vivo com dispositivo, tipo de evento,
   código, nome e keysym; botão "copiar relatório".
5. **Associação tecla→ação** com catálogo Omarchy (emojis, screenshot, AltGr
   hold, volume, mídia, apps, comandos, atalho personalizado).
6. **Aplicação segura**: prévia do diff, aplicação no bloco gerenciado com
   backup, reload e rollback em caso de erro.
7. **Teste**: tecla pressionada produz a ação esperada; desfazer restaura tudo.

Limitações declaradas no MVP: a captura evdev do diagnóstico exige autorização
(pkexec) ou o usuário no grupo `input`; HID++ exige regra udev; teclas sem
evento só são remapeáveis se o firmware as expuser via HID++.

## 10. Riscos e pontos abertos

- Confirmar por captura o que Emoji/Ditado enviam (hipótese: `Super + .` /
  `Super + H`). Se Ditado enviar `H` puro, o caso depende de HID++.
- `hid-vivaldi` pode consumir/transformar eventos antes do evdev.
- HID++ no K380s precisa de teste real (`solaar show`/cliente próprio) após a
  regra udev.
- Per-device binds do Hyprland exigem o nome exato do dispositivo; se o nome
  mudar (outro BOOT/transporte), o plugin deve regravar com base na detecção.
