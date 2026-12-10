# Spec — Menu de pausa, voltar do Android e pausa automática (W1.1, W1.2, W1.3)

> Dono: Fluxo & Input (Ponte). Status: **rascunho para aceite**, sem código ainda.
> Base: `docs/plan-qa-report-2026-12.md` §4 Onda 1; relatório §5.1 e §6.5; achado `docs/qa/w0-fluxo-input-2026-12-08.md`.
> Integração com o tutorial (W4.1) combinada com a Trinca e registrada em `docs/spec-tutorial.md` §2.6.

## 1. Estado atual (código em `14142b0`)

- **Settings no Level** (`level_screen.gd:2451-2486`): a engrenagem abre um overlay com `controller.pause()`.
  Fecha com o botão, com um toque na sombra ou com `ui_cancel` (`:2807`). É o **único** "pause" que existe hoje.
- **Voltar do HUD** (`:928-931`): vai direto ao menu (`Game.go_to_menu()`), sem confirmar, e a tentativa se perde.
- **Voltar do Android:** o Godot sai por padrão (`quit_on_go_back`). `level_screen._notification` (`:459-476`) só
  grava o recorde do Endless em `WM_CLOSE_REQUEST`/`WM_GO_BACK_REQUEST` e não impede a saída.
- **Foco/segundo plano** (`:468-476`): `FOCUS_OUT`/`PAUSED` → `controller.pause()`. Ao voltar, `resume()` acontece
  sozinho, sem mostrar nada.
- A árvore **nunca** é pausada (`get_tree().paused` não aparece no código). O controller tem `pause()/resume()`,
  que param o `TimerManager`.

## 2. Comportamento desejado

### 2.1 Menu de pausa (W1.1)

**Como abrir:**
- Botão **Pausa** no HUD.
- **Esc** no PC e **Start** no gamepad (ação nova `pause` no InputMap, com Esc e Start).
- **Voltar do Android** (W1.2).
- **Auto-pausa** (W1.3).

**Quando não abre:**
- Durante a distribuição das cartas: a abertura fica guardada e o menu aparece quando a distribuição termina.
- Com Ajuda ou Settings abertos: o primeiro Esc/voltar fecha o overlay, como hoje.
- Depois do fim da fase (`_ended`): ali o voltar equivale a "Sair" da tela de fim (W1.4).

**Opções, em ordem:**

| Opção | Ação | Confirmação |
|---|---|---|
| Continuar | Fecha a pausa e retoma o relógio | não |
| Reiniciar | `Game.restart_level()` | **sim** |
| Opções | Abre o overlay de Settings atual por cima. Ao fechar, **volta à pausa** (não retoma o jogo) | não |
| Sair | Volta ao **mapa** (`Game.go_to_map()`, novo, compartilhado com W1.4). Endless: grava o recorde antes | **sim** |

**Confirmação:** usa o padrão "toque de novo" que o jogo já tem (`reset_confirm` e `orientation_restart_warning`
no Localizer). O primeiro toque troca o texto da linha por "Toque de novo para reiniciar" / "...para sair"; o
segundo toque, ou Enter no teclado, confirma. Depois de 3 s sem confirmar, ou com o foco em outra linha, o texto
volta ao normal. Assim não entra diálogo nem arte nova. Se o usuário preferir um diálogo Sim/Não, ele usa o mesmo
painel em tamanho menor (pergunta P2).

**Relógio:** `controller.pause()` ao abrir e `resume()` só em Continuar. A pausa **não** usa `get_tree().paused`:
ambiente, tweens e música seguem rodando. O tabuleiro só não aceita toque, porque a sombra da pausa bloqueia
(`MOUSE_FILTER_STOP`). A música abaixa (−6 dB) enquanto a pausa está aberta (P3).

**Visual (sem placeholder):**
- Painel: `_make_settings_panel` (mesma moldura do Settings no Level).
- Título: `SettingsUi.title_plate` com `Localizer.t("pause")`, a mesma placa de título do Settings.
- Linhas: placas `option_normal` / `option_variant_2` do pack `assets/ui/settings` via `SettingsUi.apply_row`.
  O texto vem do Localizer, nunca da arte. As placas `Continuar_.png`, `sair_.png` e `Opcoes_.png` do kit v2 têm
  texto PT gravado e **não** são usadas.
- Foco/hover: `option_highlight` do pack.
- Botão Pausa no HUD: **pedido de asset**. Falta um ícone de pausa na linguagem do kit v2 (medalhão como
  `gear_medallion.png`, em 2 tamanhos). Até a arte chegar, a engrenagem atual **vira** o botão Pausa e o Settings
  passa a ser a linha Opções dentro da pausa. Isso evita placeholder e libera um slot no HUD (P1).
- Retrato e paisagem, PT/EN. A capacidade de linhas segue a regra do Settings (4 linhas cabem em 640x360 e 360x640).

**Entrada:**
- Toque e mouse.
- Teclado: o foco começa em Continuar; setas ↑↓ e Tab navegam, Enter ativa, Esc = Continuar.
- Gamepad: d-pad, A ativa, B = Continuar, Start fecha.
- Toque na sombra = Continuar.

**Tutorial (combinado com a Trinca):**
- `level_screen.set_pause_skip_action(callable: Callable)`. Se o Callable for válido, a linha Reiniciar vira
  **"Pular tutorial"** (`Localizer.t("tut_skip")`), **sem confirmação**.
- No tutorial, **Sair** também chama `skip_action` antes de sair e não pede confirmação.
- O gatilho é esse dado, nunca o número do Level (ADR-0001). ESC, voltar e auto-pausa funcionam igual.

### 2.2 Voltar do Android (W1.2)

- `project.godot`: `application/config/quit_on_go_back=false`. Arquivo compartilhado: avisar o orquestrador antes.
- Cada tela trata `NOTIFICATION_WM_GO_BACK_REQUEST` com a mesma regra do **Esc** e do **B** (uma ação de
  "voltar" só):

| Tela | Voltar |
|---|---|
| Level jogando | Abre a pausa |
| Level com a pausa aberta | Continuar |
| Level com Ajuda, Settings ou Opções abertas | Fecha o overlay (das Opções volta à pausa) |
| Level na tela de fim | "Sair" da tela de fim (mapa) |
| Carta de Herói | Pula a animação; com ela terminada, Continuar |
| Mapa | Menu |
| Coleção (detalhe aberto) | Fecha o detalhe |
| Coleção | Volta para quem abriu (`Game.collection_return`) |
| Menu: Opções ou Ajuda | Volta ao menu |
| Menu raiz | Confirma a saída ("Toque de novo para sair", 3 s). O segundo voltar fecha o app |
| Loading | Ignorado |

- **Endless:** o recorde continua sendo gravado. `_finish_endless_run()` roda em Sair confirmado, em
  `WM_CLOSE_REQUEST` (PC) e quando o app vai para segundo plano no meio da run (`APPLICATION_PAUSED`). Ele é
  idempotente, como hoje.
- **Implementação:** um helper central `BackNav` (autoload leve ou `static` em `Game`) converte
  `WM_GO_BACK_REQUEST` e `ui_cancel` num só sinal `back_requested`. A tela ativa responde. Isso evita duplicar a
  regra em cada `_notification`, e os testes chamam um ponto só.

### 2.3 Pausa automática (W1.3)

- `NOTIFICATION_APPLICATION_FOCUS_OUT` / `APPLICATION_PAUSED` durante o jogo (deal terminado, sem fim de fase)
  → **abre o menu de pausa**. Hoje só para o relógio.
- Ao voltar (`FOCUS_IN` / `RESUMED`), o jogo **não** retoma sozinho: a pausa continua até o jogador escolher
  Continuar.
- Se o foco cair durante a distribuição, a pausa fica armada e abre quando a distribuição termina.
- **PC:** perder o foco da janela (alt-tab) também pausa, por consistência com o relatório §6.5. Se o usuário
  preferir que só minimizar pause, fica a P4.
- O relógio não conta o tempo em segundo plano (já é assim).

## 3. Critérios de aceite (do plano, detalhados)

1. A pausa abre e fecha em todas as telas de Level (campanha, Endless e tutorial), por toque, mouse, Esc, Start
   e voltar do Android. Em retrato, em paisagem, em PT e em EN.
2. O relógio fica parado do momento em que a pausa abre até Continuar: a diferença do `elapsed` é ≤ 1 frame.
3. Reiniciar e Sair pedem confirmação, exceto no tutorial. Opções volta à pausa.
4. Nenhum voltar do Android fecha o app sem confirmação. No menu raiz, dois voltares seguidos fecham.
5. Ir para a home e voltar mostra a pausa, com o relógio parado.
6. O Endless registra o recorde em Sair, ao fechar a janela e quando o app vai para segundo plano.
7. Capturas antes/depois em 640x360, 360x640, 360x800 e 740x360, em PT e EN (pausa, confirmação e
   Opções sobre a pausa).
8. Testes: smoke novo `tests/smoke_pause.gd`, com entrada real via `parse_input_event` e notificações via
   `notification()`. O `smoke_lifecycle_notifications.gd` e o `smoke_endless.gd` são atualizados para o novo
   comportamento: o voltar não sai mais.

## 4. Arquivos previstos

- `scripts/ui/level_screen.gd`: pausa, HUD e back/notificações.
- `scripts/ui/pause_menu.gd` (novo, static builder como `help_panel.gd`), para não crescer mais o `level_screen`.
- `scripts/game.gd`: `go_to_map()` e o helper de voltar.
- `scripts/ui/main_menu.gd`, `level_select_map.gd`, `collection_screen.gd`: voltar por tela.
- `scripts/ui/localizer.gd`: chaves novas. **Escopo da Vitral (glossário):** combinar antes de editar.
- `project.godot`: `quit_on_go_back` e a ação `pause`. **Arquivo compartilhado:** combinar com o orquestrador.

**Chaves novas no Localizer:**

| Chave | PT | EN |
|---|---|---|
| `pause` | Pausa | Paused |
| `resume` | Continuar | Resume |
| `restart` | Reiniciar | Restart |
| `restart_confirm` | Toque de novo para reiniciar | Tap again to restart |
| `leave_level` | Sair | Quit |
| `leave_confirm` | Toque de novo para sair | Tap again to quit |
| `quit_app_confirm` | Toque de novo para sair do jogo | Press back again to exit |

## 5. Perguntas para o usuário

- **P1:** até chegar a arte do ícone de pausa, a engrenagem do HUD **vira** o botão Pausa e o Settings fica dentro
  dela (recomendado), ou o HUD ganha um 4º botão só depois da arte?
- **P2:** confirmação "toque de novo" (recomendado: sem arte nova, padrão já usado no jogo) ou diálogo Sim/Não?
- **P3:** abaixar a música durante a pausa?
- **P4:** no PC, perder o foco da janela (alt-tab) também abre a pausa (recomendado) ou só ao minimizar?
