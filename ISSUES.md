# ISSUES

Melhorias e limitações conhecidas do Tecla Dó, na ordem em que eu atacaria.

## UX do painel

- [ ] **Busca no catálogo de ações.** A lista cresce a cada ação nova; um
  `FilterInput` no topo resolveria.
- [ ] **Navegação por teclado no mapa.** Setas para andar entre as teclas,
  Enter para preparar a ação recomendada, sem depender do mouse.
- [ ] **Sugestão automática da ação a partir do diagnóstico.** Ao gravar
  `SUPER + L`, o inspetor já sabe que "Atualmente: Cycle workspace layout" —
  poderia oferecer essa ação como primeiro item ("usar esta").
- [ ] **Teste da tecla depois de aplicar.** Um botão "testar" que escuta o
  próximo evento e mostra em toast qual ação disparou.
- [ ] **Diff na prévia.** Hoje a prévia mostra o bloco gerado; mostrar também
  o que muda em relação ao bloco atual (linhas adicionadas/removidas).
- [ ] **Habilitar/desabilitar bind sem remover.** Uma atribuição desligada
  mantém o histórico em vez de sumir da lista.
- [ ] **Reset por tecla.** Voltar a tecla ao padrão do perfil em um clique.

## Gravação de teclas

- [ ] **Gravação manual assistida.** Para teclas que não enviam evento, montar
  a combinação clicando em chips de modificador (SUPER/CTRL/ALT/SHIFT) + nome
  da tecla.
- [ ] **Aviso melhor para teclas de edição.** O aviso de "sem modificador"
  cobre letras/dígitos, mas `Delete`, `Backspace`, `Tab` e `Return` também são
  consumidos na digitação normal se virados bind.
- [ ] **Submap ausente.** Se o bloco gerenciado for removido, o gravador perde
  a proteção contra binds globais silenciosamente; detectar e avisar.
- [ ] **Binds `submap_universal`** (volume etc.) continuam disparando durante a
  gravação; documentar ou oferecer opção de gravar mesmo assim.

## Remapeamento e hardware

- [ ] **Regra udev instalável pela UI** (`pkexec`) para dar acesso `uaccess`
  ao hidraw e ao evdev: acabaria com o prompt de autorização em cada captura.
- [ ] **UI de HID++.** Listar features e controles (0x1b04), permitir divert e
  reprogramação com confirmação e backup do estado original.
- [ ] **Detecção da tecla em uso.** Hoje o painel abre no último teclado
  selecionado; com um listener evdev acessível daria para abrir no teclado que
  realmente acabou de digitar.
- [ ] **Estado do Fn lock** (Fn+Esc) ao vivo, se o firmware expuser
  (`FN_INVERSION` 0x40A0).

## Barra e widget

- [ ] **Rótulo reativo.** O nome na barra é calculado uma vez ao iniciar;
  reagir a mudanças em `assignments.json` e na conexão do teclado (sem polling).
- [ ] **Ícone de desconectado.** Um selo quando o teclado do perfil não está
  presente.

## Dados e perfis

- [ ] **Mover o estado para `XDG_STATE_HOME`** (`~/.local/state`), deixando
  `~/.config` só para configuração.
- [ ] **Exportar/importar personalizações** para compartilhar perfis ajustados
  com a comunidade.
- [ ] **Validador de perfil** por schema (`jsonschema`-like, stdlib) rodável no
  CI e no menu de desenvolvimento.
- [ ] **Documentar o formato do perfil** para contribuições (física, Fn,
  eventos, compatibilidade).

## Qualidade

- [ ] **Testes Python** para validação de payload, geração do bloco e
  strip/rollback (`unittest`, stdlib).
- [ ] **Testes QML** dos modelos JS (`Actions.js`, `Chord.js`,
  `KeyboardModel.js`) via `qmltestrunner`.
- [ ] **CI no GitHub Actions** rodando os testes, `json.tool` e `py_compile`.
- [ ] **LICENSE** (MIT está declarado no manifesto, mas o arquivo não existe).
- [ ] **Screenshot no README.**

## i18n

- [ ] **Mensagens do backend no catálogo.** O Python emite mensagens em
  português; passar códigos de erro e traduzir no QML cobriria os 50 idiomas
  do Omarchy.

## Limitações conhecidas (hardware/firmware, não são bugs)

- Teclas que o firmware não expõe em nenhum evento só podem ser remapeadas via
  HID++ (divert/reprogramação), quando o dispositivo permitir.
- O evento de algumas teclas é idêntico ao de uma tecla comum (ex.: ditado =
  `Super + H`); o remapeamento é por dispositivo, não dá para distinguir
  *qual* tecla física gerou a combinação.
- `hl.device` só vale quando o teclado está conectado no momento do reload.
- A captura evdev exige autorização (`pkexec` ou grupo `input`).
