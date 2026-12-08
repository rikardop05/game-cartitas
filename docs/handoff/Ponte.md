# Handoff — Ponte (FLUXO & INPUT) — 08/12/2026 ~13:10

## Estado
- Concluídos e aprovados: W0.1/W0.2 (achado), W1.4/W1.5 (`docs/qa/review_W1.4_W1.5_fluxo_input.md`), W1.1–W1.3 pausa / voltar do Android / auto-pausa (`docs/qa/review_W1.1_W1.3_pausa.md`; o desvio do BackNav foi aceito pelo orquestrador).
- **Fatia atual (código pronto e testado, FALTAM as capturas "before", a revisão da Lupa e o relatório):**
  - W2.8: tocar no cadeado de um Level, de 16–30 ou do Infinito mostra o que falta. É o rótulo "LockHint" ao lado do cadeado, por 3 s, e também entra no tooltip. Fica em `level_select_map.gd`: `_lock_requirement`, `_endless_requirement`, `_show_lock_hint` e `_hide_lock_hint`.
  - W4.6: o recorde aparece no mapa.
    - Ícone de medalha "LevelMedal%02d" ao lado das estrelas (`res://assets/ui/rewards/medal.png`).
    - " · recorde mm:ss" e " · medalha" no tooltip e no FocusLabel.
    - Os dados vêm só dos MÉTODOS da Trinca (`best_time(id)` −1 se não há recorde, `has_medal(id)`), protegidos por has_method.
    - No toque, só a medalha aparece; o tempo fica no tooltip e no foco.
  - W3.7: Sair escondido no mobile. Está em `main_menu.gd`: `_is_mobile()` + `static var mobile_override` (os testes usam 1).
  - Erro `main_menu.gd:339`: `_relayout_after_resize` confere `is_inside_tree()` antes de cada await.
  - W2.5: safe area. Ver `scripts/ui/safe_area.gd` (sem class_name; preload). O fundo continua de ponta a ponta; o conteúdo fica no retângulo seguro.
    - Level: offsets do nó Layout; `_layout_origin()` e `_global_layout_rect()`.
    - Mapa: header e MapViewport.
    - Menu: board, logo e ícones.
    - Collection: scroll e header.
    - O Note9 não tem notch, então os testes usam `SafeArea.simulated_insets` (px de janela).
  - Correção de agora: o `smoke_main_menu` 'portrait map supports drag-pan' quebrou por causa do meu `_apply_safe_area()`. Ele regravava os offsets do MapViewport em todo `_layout_map` e desfazia um size posto de fora. Agora só grava quando os insets mudam (`_safe_applied_header` e `_safe_applied_map`). smoke_main_menu, smoke_map_input e smoke_safe_area estão OK.
- **Capturas:** `docs/visual-reference/w2_5_safe_area/`.
  - `after_*`: 72 arquivos completos. São level, pause, map, map_lockhint, map_endlesshint, map_record, menu, menu_mobile e collection, em 360x640, 360x800, 640x360 e 740x360, PT/EN, com o recorte simulado como uma faixa preta.
  - `before_*`: INCOMPLETAS (1 arquivo). O HEAD b84b98c não tem `Game.go_to_map()`.
  - Para terminar: no script de captura, trocar `_game.go_to_map()` por `change_scene_to_file("res://scenes/<cena do mapa no HEAD>")` quando `not _game.has_method("go_to_map")`, e rodar de novo só o "before".
  - O script é `C:\Users\Ricardo\AppData\Local\Temp\claude\s\737747784124\scratchpad\cap_safe.gd` (args: `<out_dir> before|after`).
  - O worktree do HEAD fica em `C:/Users/Ricardo/AppData/Local/Temp/claude/s/737747784124/scratchpad/before_wt2`. Remover depois com `git worktree remove --force <caminho>`.
- **Na fila (pedido do orquestrador, NÃO iniciado por causa da pausa):** auto-pausa por home no Note9. No relatório parcial da Lupa (`docs/qa/note9_roteiro/RELATORIO_parcial.md`), o relógio andou cerca de 13 s em segundo plano e a pausa não estava aberta ao voltar.
  - Investigar NOTIFICATION_APPLICATION_PAUSED e FOCUS_OUT no `level_screen.gd` (`_auto_pause`) e se o relógio usa tempo de parede.
  - Garantir que o recorde do Endless (`_checkpoint_endless_best`) e o save sobrevivem quando o sistema mata o processo.
- Depois: o roteiro restante da Lupa no Note9, a revisão da fatia acima e a bateria.

## Arquivos (não commitados, meus nesta fatia)
- `scripts/ui/safe_area.gd` (novo).
- `scripts/ui/level_select_map.gd`: W2.8, W4.6, W2.5 e `_place_endless_button`.
- `scripts/ui/main_menu.gd`: W3.7, :339 e W2.5. A Vitral também mexe nele; avise antes.
- `scripts/ui/level_screen.gd`: pausa e W2.5. É COMPARTILHADO com Vitral, Trinca e Forja; releia antes de cada Edit.
- `scripts/ui/collection_screen.gd` (W2.5) e `scripts/ui/localizer.gd` (chaves lock_hint_*, map_best_time, map_medal, pause*, quit_app_confirm).
- `project.godot` (quit_on_go_back=false e ações pause/toggle_fullscreen) e `hero_card_reveal.gd` (handle_back).
- Testes: `smoke_pause`, `smoke_back_nav`, `smoke_map_input` e `smoke_safe_area` (novos), além de ajustes em smoke_settings, smoke_endless, smoke_music_rotation e repro_hud_bounds.

## Combinados com o time
- Trinca: getters do ProgressManager só por método (`best_time`, `best_combo`, `attempts`, `level_bonuses`, `has_medal`, `medal_count`). A gravação entra no W4.5 dela. O tutorial usa `set_pause_skip_action(callable)`, e `skip_action.call(exit_to_menu)` faz a troca de cena.
- Vitral: avisar de cada chave nova do Localizer. No level_screen, a gaveta da Reserva usa `_layout['viewport']` ou o tamanho do Layout, não get_viewport_rect(), porque os rects do LevelLayout são locais ao Layout.
- **Os 2 FAIL de layout da bateria das 12:50** (test_level_layout reserve_closed fora da tela; test_board_envelope L2/L4 "did not shrink") vêm do W2.4 da Vitral em `level_layout.gd` (reserve_closed e deck_y novo). Não são do W2.5. A Vitral foi avisada com o diagnóstico; o arquivo é dela.
- Forja: só ela instala APK no Note9. Ela mexe em `game.gd` (`_change_scene`) e no `_back_arrow_cache` do level_screen.

## Armadilhas
- Em Godot, regravar `offset_*` de um Control ancorado recalcula o size e desfaz um size posto de fora. Grave offsets só quando o valor de entrada muda.
- O `run_tests.gd` completo estoura 500 s antes dos suites de layout. Para rodá-los direto, use um runner com `load(path).new()` e cada `test_*` (`Assert.clear()` e `Assert.failures`).
- Pausa pedida durante o deal só abre depois: os testes esperam até 600 frames.
- Edite .gd e .tscn só com Edit/Write. Releia antes de editar: outros agentes mudam os arquivos.

## Comandos úteis
- Smoke: `SB=$(mktemp -d); export APPDATA=$(cygpath -w $SB); ./Godot/Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/smoke_safe_area.gd`
- Bateria: `bash tools/run_battery.sh` (BATTERY_LOG=...).
- Capturas: o mesmo binário, sem `--headless`, com o script do scratchpad acima.
