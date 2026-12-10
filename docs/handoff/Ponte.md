# Handoff — Ponte (FLUXO & INPUT) — estado final da etapa PC, 08/12/2026

Tudo commitado pelo orquestrador (a6c2aa0). Em PAUSA até o usuário voltar com o Note9. Nada novo iniciado.

## Entregue e aprovado pela Lupa
- **W0.1/W0.2, W1.1–W1.5:** pausa, botão voltar do Android, auto-pausa, derrota/vitória, clique no mapa no PC. Revisões em `docs/qa/review_W1.*`.
- **W2.5 (safe area), W2.8 (dica do cadeado), W3.7 (Sair escondido no mobile), W4.6 (recorde/medalha no mapa):** capturas em `docs/visual-reference/w2_5_safe_area/` e `w2_8_w4_6_fix/`. O O-33 fixou o rótulo numa faixa de borda no mapa (`_place_fixed_hint`, `_fit_label`).
- **Prioridade 1/2:** `smoke_endless` corrigido (teste: `tutorial_done=true` e texto do tooltip via Localizer). Auto-pausa ao ir para o Home: aprovada no Note9 pela Lupa. Notificações do SO chegam com o nó "bloqueado"; por isso `_auto_pause`, `_restore_pause_after_background` e `_build_pause_overlay` usam `call_deferred`. Testes usam `propagate_notification`.
- **W3.6 (fallback do gerador + erro amigável):** `scripts/core/level_board_fallback.gd` (tabuleiro plano de 1 camada, verificado pelo SolvabilityChecker), seam `LevelLoader.simulate_generation_failure`, painel `BoardErrorPanel` no `_show_error` (Tentar de novo / Voltar; Android back sai). `tests/smoke_board_fallback.gd` com 342 checks. Capturas em `w3_6_board_error/`.
- **W4.4 (combos):**
  - `scripts/core/combo_tracker.gd`: janela de 7 s no tempo de jogo (`_play_clock`), x1→x5, `best_level` e `combo_count`. O W4.5 da Trinca lê `_combo.best_level`.
  - `screen_shake.gd` `add_match(level)`; `endless_run.record_match(n, mult)`; pool `combo` em `mascot_lines.gd` e `mascot.gd`; chaves `npc_*_combo_1..3` no Localizer.
  - `level_screen.gd`: `_combo`, `MatchGroup.combo_level`, registro em `_apply_move`, `_play_match` (pitch, shake, haptics, fala), `_show_combo_popup` (placa A-3, z 2100 acima das FX; o balão do mascote some enquanto a placa está no ar e a fala vem 0,8 s depois).
  - Testes: `test_combo_tracker.gd`, `smoke_combo.gd`, `test_screen_shake.gd` ajustado. Capturas em `docs/visual-reference/w4_4_combo/` (32).

## ITENS DE APARELHO (Note9, só a Forja instala APK; sem adb até o usuário voltar)
1. W3.6: botão voltar do Android na tela de erro do tabuleiro, e o tabuleiro de fallback real num Level (usa `simulate_generation_failure` só em teste; no aparelho precisa de um Level que falhe de fato ou de build de teste).
2. W4.4: sentir a janela de 7 s (ajustável 6–8 s em `ComboTracker.COMBO_WINDOW_S`), a vibração (`Game.HAPTIC_COMBO_MS`, a partir do x3) e o pitch por degrau.
3. W4.4: confirmar que a lasca de balão à esquerda da placa em 740x360 x5 some inteira.
4. W4.4: contraste do rótulo "COMBO xN" sobre a explosão em retrato (nit da Lupa; se fraco, aumentar `outline_size` em `_show_combo_popup`).
5. W2.5: safe area com recorte real (o Note9 não tem notch; só simulado por `SafeArea.simulated_insets`).

## Pendências conhecidas (não minhas)
- `test_gameplay_wave4` não compilava por `ResultSummary` (W4.5 da Trinca); precisa de `Godot --headless --path . --import` após criar classe nova.
- Estrelinha solta no topo da moldura no estado de erro do tabuleiro (W3.6): nó não identificado, pré-existente. Não corrigida.
- Erro `Cannot blit_rect in compressed image formats` em smokes headless vem de `ui_helpers.gd` com as texturas comprimidas da Forja (W3.1); inofensivo.

## Combinados com o time
- Trinca: getters do ProgressManager só por método (`best_time`, `best_combo`, `attempts`, `level_bonuses`, `has_medal`, `medal_count`).
- Vitral: avisar de cada chave nova do Localizer. `level_screen.gd`, `main_menu.gd` e `localizer.gd` são compartilhados: releia antes de cada Edit.
- Forja: só ela instala APK no Note9.

## Armadilhas
- Edite .gd/.tscn só com Edit/Write. O Edit exige Read prévio e falha se o arquivo mudou; releia.
- Classe nova (`class_name`) exige `--import` antes dos testes.
- `run_tests.gd` completo leva ~20 min (suíte estatística do gerador): rode em segundo plano com timeout alto.
- Notificações do SO (PAUSED/FOCUS_OUT) bloqueiam `add_child` no nó: use `call_deferred`.
- Nas capturas, a janela pode perder o foco e disparar a auto-pausa: feche com `_close_pause` no script.

## Comandos úteis
- Smoke: `SB=$(mktemp -d); export APPDATA=$(cygpath -w $SB); ./Godot/Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/smoke_combo.gd`
- Bateria: `bash tools/run_battery.sh` (BATTERY_LOG=...).
- Capturas: mesmo binário sem `--headless`; scripts de captura no scratchpad da sessão (cap_combo.gd, cap_err.gd, cap_safe.gd).
