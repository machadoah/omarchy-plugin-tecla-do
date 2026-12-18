# Keyboard Manager

Gerenciador visual de teclados por dispositivo para o Omarchy Linux, inspirado
no Logitech Options+. Conecte o teclado, selecione o modelo, veja o mapa físico,
entenda o que cada tecla envia e associe teclas especiais a ações do Omarchy.

- Plugin de shell do Omarchy (`panel`), feito em Quickshell/QML.
- Perfis de teclado são **dados** (JSON), independentes da interface.
- Binds aplicados são **específicos do dispositivo** (Hyprland 0.57+), sem
  afetar outros teclados conectados.
- Toda escrita em configuração passa por backup, validação e rollback.

## Requisitos

- Omarchy 4.x com Hyprland 0.57+ (binds por dispositivo) e Quickshell 0.3+.
- Python 3 (stdlib) para os helpers do backend.
- Opcional: `luac`/`lua` para validar a sintaxe antes de aplicar.
- Opcional: regra udev de `uaccess` no hidraw para o probe HID++ e o acesso
  ao `/dev/input/event*` para o diagnóstico (ou autorização via `pkexec`).

## Instalação

```bash
omarchy plugin add https://github.com/machadoah/omarchy-plugin-tecla-do --enable
# ou, durante o desenvolvimento:
ln -s "$PWD" ~/.config/omarchy/plugins/io.github.machadoah.omarchy-plugin-tecla-do
omarchy plugin enable io.github.machadoah.omarchy-plugin-tecla-do
```

Abra com:

```bash
omarchy-shell shell toggle io.github.machadoah.omarchy-plugin-tecla-do
```

Ou pelo botão de teclado na barra (o plugin instala um `bar-widget`):

```bash
omarchy bar put io.github.machadoah.omarchy-plugin-tecla-do --section right
omarchy bar move io.github.machadoah.omarchy-plugin-tecla-do --section left
omarchy plugin disable io.github.machadoah.omarchy-plugin-tecla-do   # tira da barra e desabilita
```

O widget da barra mostra o ícone de teclado e o nome curto do teclado conectado
(ex.: `󰌌 K380s US`). Opções por widget:

```bash
omarchy bar set io.github.machadoah.omarchy-plugin-tecla-do showLabel false       # só o ícone
omarchy bar set io.github.machadoah.omarchy-plugin-tecla-do labelOverride "Meu teclado"
```

E crie um atalho, se quiser:

```lua
o.bind("SUPER + CTRL + K", "Keyboard Manager",
  "omarchy-shell shell toggle io.github.machadoah.omarchy-plugin-tecla-do")
```

Deep-link opcional: `omarchy-shell shell summon io.github.machadoah.omarchy-plugin-tecla-do '{"profile":"logitech-k380s","section":"keyboard"}'`.

## Seções

| Seção | O que faz |
|---|---|
| Devices | Teclados detectados (evdev, hidraw, nome no Hyprland) e perfil casado |
| Keyboard | Mapa físico interativo, alternância Fn, gravação automática da combinação e escolha de ação |
| Functions | Classificação: nativo, remapeável, limitado pelo hardware |
| Shortcuts | Atribuições preparadas, prévia, aplicação e rollback |
| Diagnostics | Captura de eventos ao vivo e probe HID++ |
| Profiles | Perfis disponíveis, perfil ativo e verificações pendentes |
| Settings | Nome exibido na barra, posição do widget e caminhos de dados |

## Como funciona

```
Teclado físico
   │  firmware emula atalhos do SO (ex.: Super + H na tecla de ditado)
   ▼
evdev / hidraw (driver hid-vivaldi, HID++ na coleção 0xff43)
   │
   ▼
Hyprland: bind por dispositivo em ~/.config/hypr/bindings.lua
   o.bind("SUPER + H", ..., { device = { inclusive = true, list = { "pebble-k380s" } } })
   │
   ▼
Ação do Omarchy (ex.: omarchy-shell shell toggle omarchy.emojis)
```

O painel é uma superfície layer-shell centralizada com foco de teclado.
Ao selecionar uma tecla sem evento conhecido, o inspetor entra em gravação
sozinho: pressione a tecla e a combinação é preenchida (isso não precisa de
root). Combinações já tomadas por um atalho global podem ser consumidas pelo
compositor antes de chegar ao painel; nesse caso use a seção Diagnostics,
que lê o dispositivo evdev direto.

- O plugin escreve **apenas** o bloco delimitado
  `-- >>> keyboard-manager ... >>>` em `~/.config/hypr/bindings.lua`.
- Antes de cada escrita há backup em
  `~/.config/omarchy/omarchy-plugin-tecla-do/backups/`.
- Após escrever, o plugin recarrega o Hyprland e lê `hyprctl configerrors`;
  se houver erro, o backup é restaurado automaticamente.
- Atribuições ficam em `~/.config/omarchy/omarchy-plugin-tecla-do/assignments.json`.
- Nenhum privilégio de root é usado para binds. Root/`pkexec` só aparece no
  diagnóstico evdev e no acesso hidraw/HID++.

## Backend (linha de comando)

```bash
python3 backend/discover.py --profiles-dir profiles    # dispositivos + perfis
python3 backend/apply_bindings.py --status              # estado do bloco/backups
python3 backend/apply_bindings.py --preview --payload '<json>'
python3 backend/apply_bindings.py --apply   --payload '<json>'
python3 backend/apply_bindings.py --rollback
python3 backend/capture.py --event /dev/input/event11   # precisa de permissão
python3 backend/hidpp.py --hidraw /dev/hidraw1 --probe --controls
```

## Segurança

- Somente o bloco gerenciado é alterado; o resto do `bindings.lua` é preservado.
- Combinações, nomes de dispositivo e comandos são validados antes de virar Lua.
- Conflitos com atalhos existentes são detectados via `hyprctl binds -j` e
  exibidos na prévia.
- Rollback automático em erro de configuração e manual pela interface.

## Perfis

Cada perfil em `profiles/*.json` guarda: identificação (`vendorId:productId`),
layout físico (fileiras, teclas, larguras), funções primárias/secundárias (Fn),
teclas especiais, compatibilidade e verificações pendentes. Adicionar um teclado
é criar um JSON - nenhuma mudança na interface é necessária.

Perfis incluídos: `logitech-k380s` e `generic-us` (fallback).

## Limitações conhecidas

- Teclas que o firmware não expõe de forma alguma só podem ser remapeadas via
  HID++ (divert/reprogramação), que exige permissão no hidraw e ainda é
  experimental (`backend/hidpp.py`).
- A captura evdev precisa de autorização (`pkexec`) ou do usuário no grupo
  `input`.
- Mensagens do backend Python estão em português; a interface segue os
  catálogos em `i18n/` (en, pt-BR).
- O significado exato de Emoji/Ditado no K380s deve ser confirmado na seção
  Diagnostics (hipótese atual: `Super + .` e `Super + H`).

## Desenvolvimento

```bash
omarchy plugin validate .
omarchy agent look plugin .          # widgets de barra
omarchy-shell shell reloadPlugins    # recarrega o plugin no shell
```

Estrutura: `Panel.qml` (entrada), `Backend.qml` (estado/processos),
`Section*.qml` (seções), `KeyCap.qml`/`KeyboardView.qml`/`KeyInspector.qml`
(componentes), `models/` (lógica JS), `profiles/` (dados), `backend/` (helpers
Python), `i18n/` (catálogos).

## Licença

MIT.
