# W0.1 / W0.2 — Achado no PC (Fluxo & Input, 08/12/2026)

Código: `14142b0` (branch `feat/qa-report-cycle`). Godot 4.7, janela real (GPU), entrada injetada com
`Input.parse_input_event`, que é o mesmo caminho que o DisplayServer usa para eventos do SO. Cada caso
roda com save novo e user data isolado (`APPDATA` temporário). Scripts de reprodução (fora do repo):
`repro_end.gd` (joga a fase 1 com cliques reais até perder, ou força `WON` no controller e deixa a tela
seguir o próprio `_check_end`), `repro_map.gd` e `key_map.gd`.

Não fiz clique de SO (SendInput) no `.exe`: o Windows não deixou a janela do jogo ir para o primeiro
plano (o usuário estava com outro aplicativo em tela cheia) e o clique cairia nele. O teste no aparelho
fica com a Lupa (Note9).

## W0.1 — Tela de derrota e de vitória

| Caso | Retrato | Paisagem |
|---|---|---|
| Derrota real (zona 7/7 + 1), mouse em Tentar de novo | reinicia | reinicia |
| Derrota, toque (ScreenTouch → mouse emulado) | reinicia | — |
| Derrota, Enter / Espaço | **nada** | **nada** |
| Vitória, mouse ou toque em Repetir (depois da Carta de Herói) | reinicia | reinicia |
| Vitória, Enter / Espaço | **nada** | — |

**Por toque e mouse: não reproduziu no PC.** O código não pausa a árvore (`get_tree().paused` não aparece
em lugar nenhum). Os botões são `MOUSE_FILTER_STOP`, os filhos da placa são `IGNORE`, e nada com `STOP`
entra na árvore depois do overlay. A lógica da derrota não mudou desde a build testada pelo QA (05/12):
`13513ea` e `db09bea` só mexeram na composição. O relógio "congelado" é esperado, porque `_show_end` faz
`set_process(false)` (`scripts/ui/level_screen.gd:3965`). O toque no Note9 está com a Lupa.

**Teclado e gamepad: reproduz.**
- Causa: `_make_face_button` cria todas as placas com `focus_mode = FOCUS_NONE`
  (`scripts/ui/level_screen.gd:4685`). As placas da derrota (`:4101-4110`) e da vitória usam essa função.
  Ninguém pega o foco (`gui_get_focus_owner()` volta vazio) e nenhum `_unhandled_input` trata
  `ui_accept`/`ui_cancel` no fim da fase (`:2807` só fecha Ajuda e Settings).
- A vitória tem outra camada: a Carta de Herói (`scripts/ui/hero_card_reveal.gd`, z acima da vitória,
  `STOP` na tela toda) só aceita ponteiro. O primeiro toque pula a animação (`:482-491`) e o segundo
  aperta Continuar. Isso está certo para toque, mas pelo teclado a vitória fica presa atrás da revelação.

**Outros achados:**
- "Sair" da derrota e da vitória chama `_on_back` → `Game.go_to_menu()` (`level_screen.gd:4108`,
  `:4603-4606`). O critério do W1.4 é voltar ao **mapa**, e o `Game` não tem `go_to_map()`; hoje só
  `main_menu.gd:1182` e `collection_screen.gd:38` trocam para `level_select.tscn`.
- O botão Voltar do HUD também vai direto ao menu, sem confirmação, e a tentativa se perde
  (`level_screen.gd:930`). Isso entra no W1.1 e no W1.2.

## W0.2 — Clique no mapa no PC

Fase 1 e fase 12 liberadas, janelas de 1280x720 e 2490x1401 (tamanho do relatório) em paisagem, e
720x1280 em retrato:

| Clique | Resultado |
|---|---|
| Instantâneo: press+release sem nenhum motion (1 frame ou no mesmo frame) | abre |
| Com hover antes | abre |
| Duplo clique | abre **duas vezes** (`pressed` emitido 2x) |
| Micro-movimento de 3, 9 e 14 px | abre (o limiar do pan é 10 px no eixo do pan) |
| Press longo (300 ms), como num touchpad lento | abre |
| Teclado: Tab → nó 1 → Enter/Espaço | abre |

**Clique no centro do nó: não reproduziu.** O mapa já lê `InputEventMouseButton` direto
(`scripts/ui/level_select_map.gd:505-551`). A lógica de toque é a mesma da build de 05/12
(`17a9ab5`): só mudou o eixo do pan.

**Reproduziu uma causa provável da queixa ("clica e nada acontece"):**
1. **O pino do herói cobre o nó atual, mas não é clicável.** O alvo do toque é só o retângulo de 48x48
   do botão (`_node_at`, `:597-611`). O pino (`_pin`, `MOUSE_FILTER_IGNORE`, `:352-397`) fica acima
   dele. Medi com save novo: em paisagem o pino ocupa y 243–296 e o nó 1 ocupa y 279–327, então os 68%
   de cima do pino, onde está o rosto do herói, não respondem. Em retrato o pino ocupa y 450–537 e o nó
   y 524–572, e 85% do pino não respondem. O jogador clica no retrato do herói, que é o alvo natural, e
   nada acontece.
2. **Nó bloqueado não dá retorno.** Com save novo só a fase 1 está liberada. O relatório testou "a 1 e a
   12", e a 12 está bloqueada: o clique é ignorado em silêncio (`_node_at` pula `disabled`).
3. **Sem hover e sem tooltip no PC.** Os botões dos nós são `MOUSE_FILTER_IGNORE` (`:139`), então o
   `tooltip_text` (`:136`) nunca aparece e não há mudança de cursor nem destaque. Nada indica o que é
   clicável. O relatório pede tooltip no hover.
4. **Foco do teclado invisível.** O nó usa `StyleBoxEmpty` no estado `focus` (`:145`), e o Tab também
   para nos nós bloqueados (`LevelNode02` recebe foco).
5. **O duplo clique chama `Game.start_level` duas vezes**, ou seja, duas trocas de cena seguidas.

Observação fora do escopo: o `.exe` com user data novo abre em **retrato** (janela de 761x1353 neste
monitor), porque a orientação padrão do save é retrato.

## Proposta de correção

### W1.4 — Fim de fase
1. As placas do fim de fase (derrota, vitória, fim do Endless e o Continuar da Carta de Herói) ficam
   focáveis, com foco visível (tint de hover da própria placa, sem StyleBoxFlat novo). O botão
   principal pega o foco quando o overlay aparece: Tentar de novo na derrota, Continuar na vitória.
   Setas e Tab navegam entre as placas. Em vez de mudar o padrão de `_make_face_button`, que outros
   botões usam, o fim de fase passa um parâmetro `focusable`.
2. `ui_accept` aperta o botão com foco. `ui_cancel` (Esc, B do gamepad, voltar do Android) equivale a
   **Sair** no fim de fase. Na Carta de Herói, `ui_accept` pula a animação e depois faz Continuar.
3. Criar `Game.go_to_map()` e usá-lo no Sair da derrota e da vitória, inclusive no Endless, cujo nó
   fica no mapa.
4. Uma trava `_end_action_taken`: o segundo toque ou o duplo clique em Tentar de novo/Sair não dispara
   outra troca de cena.
5. A pausa (W1.1) **não** usa `get_tree().paused`. Ela continua no modelo atual
   (`controller.pause()` + overlay), e a hipótese do relatório não passa a valer. Se um dia a árvore for
   pausada, overlays e pausa vão precisar de `PROCESS_MODE_ALWAYS`.
6. Teste: um smoke com entrada real (`parse_input_event`) para mouse, toque, teclado e ação de gamepad
   na derrota e na vitória, em retrato e paisagem. O `smoke_defeat.gd` de hoje só confere se há
   callback conectado e não clica.
7. Se a Lupa reproduzir a falha de toque no Note9 com o código atual, investigo com log no aparelho
   (controle sob o toque) antes de fechar o W1.4.

### W1.5 — Mapa no PC
1. **O alvo do toque inclui o pino.** `_node_at` também aceita o retângulo do pino para o nó que o pino
   marca (o nó vem do próprio `_place_pin`, que é dado, nunca um número fixo).
2. **Hover:** ao mover o mouse sobre um nó liberado, o mapa mostra o cursor de mão e um destaque leve
   (escala ou brilho da arte existente) e põe o tooltip do nó no `_map_viewport`. Os nós continuam
   `IGNORE` para não voltar o toque em dobro.
3. **Nó bloqueado:** o clique dá retorno (shake curto e som seco) e mostra o que falta. Isso combina com
   o W2.8 da Vitral, que trata do cadeado.
4. **Teclado:** o foco começa no nó atual. Os nós bloqueados ficam fora da navegação. O foco é visível
   (`_focus_ring`, que já existe para o Endless) e o mapa rola para manter o nó em foco à vista. Esc
   volta ao menu.
5. **Duplo clique:** uma trava `_launching` ignora a segunda ativação.
6. Teste: estender `tests/smoke_map_drag.gd` com clique instantâneo, duplo clique, clique no rosto do
   pino, nó bloqueado e Tab+Enter.
