# Handoff — Trinca (Gameplay & Tutorial) — 08/12/2026

Papel: itens W2.6, W2.9, W3.6 e W4.1 a W4.5 de `docs/plan-qa-report-2026-12.md`. Leia as regras permanentes da secao 3 do plano. Specs aprovadas: `docs/spec-tutorial.md` e `docs/spec-combos-results.md` (decisoes do usuario na secao 6 de cada uma).
Ordem dada pelo orquestrador: W2.6, W2.9, tutorial (W4.1-W4.3), combos e resultado com medalha (W4.4-W4.5). A Lupa revisa cada bloco antes do relatorio ao orquestrador (`maestri ask "Claude Code" "<relatorio>"`).

## Estado
- **Bloco 1 (W2.6 + W2.9): APROVADO pela Lupa e reportado ao orquestrador.** Reviews em `docs/qa/review_W2.6_W2.9_trinca_bloco1.md` e `docs/qa/review_W2.6_tremor.md`. Nit aceito: em retrato o tremor fica quase escondido pela carta de cima.
  - Vibracao no aparelho: a Forja ja ligou `permissions/vibrate=true` em `export_presets.cfg`. Para testar no Note9, peca a ela o build (combinei pedir junto com o tutorial). O APK de debug atual nao tem a permissao.
- **ESTADO FINAL NO PC (08/12, tudo commitado em a6c2aa0): em PAUSA ate o usuario voltar com o Note9. Nao comecar nada novo.**
  - **W4.1 tutorial, W4.2 abas Regras/Como jogar + "Rever tutorial", W4.3 MascotHints (balao pintado, sem rabo), W4.5 resultado/medalha: APROVADOS pela Lupa** (reviews em `docs/qa/review_W4.*`). Capturas em `docs/visual-reference/{gameplay_w41,help_w42,hints_w43,result_w45}/`.
  - **W4.4 (ComboTracker, shake, pitch, popup, falas, haptic x3+) passou ao Ponte (O-35).** Interface combinada: `ComboTracker` (RefCounted) com `register_match(now)`, `level_at(now)`, `multiplier()`, `best_level`, `combo_count`, guardado em `level_screen._combo`. O W4.5 le `_combo.best_level` (hoje x1 e a linha some). Do meu lado ja existem `AudioManager.play_match/combo_pitch`, as chaves `combo_popup` e `mascot_combo_1..3`, `HAPTIC_COMBO_MS`.
  - **W3.6 (fallback do gerador): foi do Ponte e esta aprovado.**
  - Testes: run_tests 402/0; smokes tutorial, tutorial_bubble, how_to_play, mascot_hints, result_flow, stars, powers_hud, blocked_card, hero_card_reveal OK. Os smokes how_to_play, mascot_hints e result_flow ainda nao estao em `tools/run_battery.sh` (nao e meu).
  - **Resultado (W4.5):** `ResultSummary` (bonus, tempo), `ResultPanel` (cartao fora do quadro, plano B da spec), `Game.complete_level(stars, rewards, result)` com `last_medal/last_result/last_final_art`. A revelacao da Carta de Heroi espera `tally_finished` (+0,3 s). Falha de aparelho/arte pendente: **arte final A-6 nao existe, entao nada aparece; o gancho de revelacao dela NAO foi codificado** (fazer com `HeroCardReveal` quando o asset chegar). Selo/combo no Infinito ("Maior combo xN") tambem fica depois do W4.4.
- **ITENS DE APARELHO (Note9, so com o usuario; APK so pela Forja):**
  1. Tutorial completo (retrato/paisagem), Pular, Rever tutorial na Ajuda do menu.
  2. Vibracao: opcao nas Configuracoes, haptic de carta coberta e de trinca (precisa do build com `permissions/vibrate`).
  3. Dicas do mascote por tempo ocioso (8 s / 12 s de intervalo / 6 por fase) e balao no aparelho.
  4. Tela de resultado: contagem do tempo, pop da medalha, revelacao da Carta de Heroi so depois da contagem, toque que pula a contagem.
  5. Combos (quando o Ponte entregar): pitch, popup e shake no aparelho.
- **Ao voltar:** pedir o APK a Forja, testar os itens acima, tratar o que a Lupa/usuario achar. Nit aberto: retrato do "Como jogar" com ~30% vazio abaixo da legenda.

## Arquivos (nada commitado; eu nao commito)
- **Meus:**
  - `scripts/ui/tutorial/tutorial_director.gd`: diretor do tutorial (veu, anel, pata, balao, Pular), mais `load_board` e `board_teaches`, que escolhem a seed por envelope.
  - `scripts/ui/speech_bubble.gd`: SpeechBubble, 9-slice so na horizontal.
  - `levels/tutorial.json`: perfil inline, seed 7005, 9 passos, `time_thresholds` 600/900, exigido pelo LevelValidator.
  - `docs/spec-tutorial.md` e `docs/spec-combos-results.md`.
  - Testes:
    - `tests/smoke_blocked_card.gd`
    - `tests/smoke_tutorial.gd`: 8 envelopes, PlayButton real com loading, execucao completa em retrato e paisagem, Pular, Sair da pausa, rever
    - `tests/test_gameplay_wave4.gd`, ja em run_tests SUITE_PATHS
    - `tests/capture_gameplay_wave4.gd`: modos covered, wiggle e tutorial
    - `tests/probe_tutorial_board.gd`
- **Compartilhados que editei:**
  - `scripts/ui/level_screen.gd`, tambem editado por Ponte, Vitral e Forja. Releia antes de cada Edit. Minhas partes:
    - o connect de gui_input no render;
    - a secao de carta bloqueada depois de `_accepts_taps`;
    - a vibracao em `_play_match`;
    - os ganchos do tutorial: `var _tutorial`, `_setup_tutorial`, `_tutorial_hud` antes de `_show_end`, o ramo do tutorial no topo de `_show_end`, `_build_ui`, que mantem o diretor nos rebuilds e chama `_tutorial_hud`, o relayout em `_on_resized` e em `_rebuild_for_settings`, os gates em `_on_card`, `_on_deck` e `_on_power`, `_star_hint` oculto no tutorial em `_update_rim_hints` (linha "3★ por mais..."), e o carregamento em `_ready` via `TutorialDirector.load_board`.
  - `scripts/game.gd`, tambem editado por Ponte e Forja (a Forja esta trocando change_scene_to_file por `_change_scene`): API de haptics, API do tutorial (`start_tutorial`, `finish_tutorial`, `tutorial_pending`) e o `tutorial_active` limpo em start_level, start_endless e go_to_menu.
  - `scripts/core/progress_manager.gd`: tutorial_done, hints_seen, final_art_unlocked, medalhas, recordes e selos.
  - `scripts/core/audio_manager.gd`, tambem editado pela Vitral: play_blocked, combo_pitch e o pitch em _play_sfx.
  - `scripts/core/level_loader.gd`: load_file, TUTORIAL_PATH e o perfil inline.
  - `scripts/ui/localizer.gd`: meu bloco no FIM de STRINGS, depois de display_revert.
  - `tests/smoke_tutorial_bubble.gd`: as chaves hint_* e tut_*.
  - `tests/run_tests.gd`: a suite wave4.

## Combinados com o time
- **Forja (save):** CURRENT_VERSION 2, e a migracao v1->v2 e dela (marca tutorial_done se ha fase completa). O meu `from_dict` so le de forma tolerante, sem regra de migracao. Os campos novos nao precisam de v3.
- **Ponte (pausa):**
  - `level_screen.set_pause_skip_action(callable)`: Reiniciar vira "Pular tutorial" e chama `call(false)`; Sair chama `call(true)`. A pausa nao troca de cena; `Game.finish_tutorial` faz a troca.
  - Ponte faz o W4.6 (recorde por fase no mapa) e le os getters `best_time` (-1.0 quando nao ha), `best_combo`, `attempts`, `level_bonuses`, `has_medal` e `medal_count`. Eles so ganham dados quando o W4.5 ligar record_result e grant_medal.
- **Vitral:**
  - Chaves novas do Localizer entram no meu bloco no fim de STRINGS.
  - A linha Vibracao das Opcoes e dela e usa `Game.haptics_supported/haptics_enabled/set_haptics_enabled` + `settings_haptics`.
  - Ela pos em `main_menu._on_play`: `if Game.tutorial_pending(): Game.start_tutorial(false); return`.
  - Avise-a antes do "Rever tutorial" (W4.2).
- **Forja:** so ela exporta e instala APK no Note9. Peca o build a ela.
- **Usuario (decisoes):**
  - Recompensa de 3 estrelas: a primeira vitoria com 3 estrelas da a Hero Card. Jogar de novo com 3 estrelas, ja tendo a carta, da a MEDALHA da fase (uma por fase, 15 no maximo).
  - Com as 15 medalhas, libera a arte final (`data/rewards.json`; nada aparece enquanto o asset nao existir).
  - Os bonus sao so estatistica e selo.

## Armadilhas
- **Cache de classes velho:** depois de criar um `class_name`, ou quando outro agente cria um, aparece "Identifier X not declared". Rode `Godot --headless --import` para regenerar `.godot/global_script_class_cache.cfg`.
- **Autoload Game em --script:** um teste `extends SceneTree` que referencia o `TutorialDirector` em tempo de compilacao falha, porque o diretor usa `Game`. Carregue com `load()` e use sem tipo (veja smoke_tutorial).
- **LevelValidator:** exige `time_thresholds` mesmo no tutorial.
- **Prewarm:** a tela de loading monta o LevelScreen antes (prewarm_only). O `_setup_tutorial` nao pode pular esse caso; esse bug ja foi corrigido.
- **SpeechBubble:** defina `custom_minimum_size` ANTES de `size`. Na ordem inversa, o minimo de um texto anterior mais longo prende a placa no tamanho antigo enquanto o texto encolhe. Isso aconteceu em 360x800, ja foi corrigido, e o smoke_tutorial confere texto dentro da placa.
- **Tabuleiro do gerador:** muda por envelope. Nunca confie numa seed so; use `board_teaches`.
- **Erros de parse momentaneos:** o level_screen pode ficar com erro de parse por segundos enquanto outro agente edita (ja aconteceu com `_on_power_empty`). Espere e rode de novo.
- **smoke_main_menu:** em 08/12 falhou em "portrait map supports drag-pan", que e do mapa e nao e meu. Sem novidade; avise a Vitral ou o Ponte se continuar.
- **Shell:** sem Python/sed em .gd ou .tscn; so Edit/Write.

## Comandos uteis
```bash
cd /e/Cartitas; export APPDATA="$(cygpath -w "$(mktemp -d)")"
./Godot/Godot_v4.7-stable_win64_console.exe --path . --headless --script res://tests/smoke_tutorial.gd
./Godot/Godot_v4.7-stable_win64_console.exe --path . --headless --script res://tests/smoke_blocked_card.gd
./Godot/Godot_v4.7-stable_win64_console.exe --path . --headless --script res://tests/run_tests.gd   # 387 testes, 0 falhas em 08/12
# capturas (com janela, sem --headless): modos covered | wiggle | tutorial
./Godot/Godot_v4.7-stable_win64_console.exe --path . --script res://tests/capture_gameplay_wave4.gd -- "E:/Cartitas/docs/visual-reference/gameplay_w41" after tutorial
```
O modo tutorial leva mais de 10 min nas 8 combinacoes: rode em background, ou passe um 4o argumento com uma vista so (ex.: `740x360_en`).
