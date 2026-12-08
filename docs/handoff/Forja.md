# Handoff — Forja (Build & Performance) — 2026-12-08

Papel: W0.4 e Onda 3 (W3.1–W3.6, W3.8, W3.9) de `docs/plan-qa-report-2026-12.md`. A Forja é a ÚNICA que exporta e instala APK no Note9 neste ciclo; os outros pedem a ela.

## Estado
- **Concluídos e commitados:** W0.4 (baseline `docs/qa/memory-baseline-2026-12.md`), W3.2/W3.3/W3.9 (d362dd5: limpeza de presets, versão única 0.1.0 em `project.godot`, build de PC sem "demo"), W3.5 save versionado + W3.4 script de assinatura release (b84b98c).
- **W3.1 compressão VRAM — aprovado pela Lupa (r1 e r2: `docs/qa/review_W3.1_compression_r1.md`, `..._r2.md`), ainda NÃO está no tronco.** Vive no worktree `E:\Cartitas_w31` (só `.import` + sondas). O orquestrador traz para o tronco num commit próprio. APK de teste: `E:\Cartitas_w31\build\android\ClawAndCrown-w31.apk` (194,5 MB; base 162 MB). Medido no Note9 em 08/12 (tabela abaixo).
- **Correção da retenção entre telas — implementada no tronco, NÃO commitada** (decisão do orquestrador: a Forja implementa). `UiHelpers.clear_screen_caches()` + `Game._change_scene(path)` nos 7 pontos de troca de cena + `_back_arrow_cache` do Level virou membro da instância. Sonda no PC: memória de textura no menu depois do Level 219 → 65 MB. Captura das transições (loading, Level, revelação da Carta de Herói, Coleção) em `docs/visual-reference/retention_fix/`, sem textura faltando.
- **APK do tronco** com vibrar + W2.9 + limpeza de caches: exportado do `E:\Cartitas_apk` e instalado no Note9 em 08/12 12:58 (VIBRATE granted=true). A Lupa foi avisada para os roteiros da pausa, do Vídeo oculto e da vibração; as capturas de Opções > Aparelho que a Vitral pediu foram repassadas a ela. `svc power stayon` desligado no fim.
- **Próximo passo do W3.1:** medir W3.1 + limpeza juntos (ver abaixo) e mandar ao orquestrador a tabela contra a meta.
- **Fila:** W3.8 (recomendação escrita sobre armeabi-v7a, só texto); capturas de Opções > Aparelho (Inclinação/Vibração) em retrato e paisagem + confirmar que a página Vídeo não aparece no Android (pedido da Vitral); build pedido pela Trinca quando W2.9 + W4.1 (tutorial) estiverem ligados. W3.6 é da Trinca.

## Medição no Note9 (MB, mediana de 3 amostras; ver `docs/qa/memory-baseline-2026-12.md` para o método)
| Tela | PSS base → W3.1 | Graphics base → W3.1 | Gfx dev base → W3.1 |
|---|---:|---:|---:|
| Menu frio | 237,7 → 256,5 | 114,3 → 90,9 | 13,4 → 6,8 |
| Mapa | 274,8 → 289,0 | 125,0 → 97,4 | 24,2 → 13,3 |
| Level 5 | 365,5 → 325,4 | 155,1 → 125,6 | 54,2 → 41,4 |
| Menu após Level | 370,1 → 328,5 | 163,2 → 127,7 | 62,3 → 43,6 |
| Coleção (fim) | 393,9 → 341,7 | 175,6 → 136,8 | 74,8 → 52,7 |
| Coleção isolada | 286,5 → 285,0 | 131,8 → 122,2 | 31,0 → 21,4 |
| Level 5 isolado | 347,7 → 325,1 | 137,8 → 145,2 | 53,6 → 44,3 |
- **Tronco com a limpeza de caches, sem W3.1** (APK `E:\Cartitas\build\android\ClawAndCrown-trunk-debug.apk`, 165,8 MB, instalado 08/12 12:58; Sair da Pausa leva ao mapa, então a sequência foi Level → mapa → menu):

| Tela | PSS | Graphics | Gfx dev | Native Heap |
|---|---:|---:|---:|---:|
| Menu frio | 261,8 | 97,0 | 12,9 | 81,3 |
| Mapa | 303,2 | 109,1 | 24,9 | 110,7 |
| Level 5 | 337,9 | 133,7 | 49,6 | 120,6 |
| Mapa após Level | 325,6 | 123,6 | 39,4 | 119,3 |
| Menu após Level | 328,4 | 121,0 | 36,9 | 124,7 |
| Coleção (fim) | 353,2 | 132,6 | 48,5 | 137,9 |
- A limpeza corta a retenção: o menu após o Level passa de 163,2 MB de Graphics (base) para 121,0 MB (Gfx dev 62,3 → 36,9). **Falta medir W3.1 + limpeza juntos**: é o que deve fechar a meta. Precisa de um APK do `E:\Cartitas_w31` com os 4 arquivos da limpeza (`scripts/game.gd`, `scripts/ui/ui_helpers.gd`, `scripts/ui/level_screen.gd` do tronco) ou o W3.1 trazido para o tronco.
- O W3.1 sozinho não fecha a meta (Graphics ≤ 120, PSS ≤ 300): falta a retenção. "Code" subiu de ~41 para ~66 MB (APK maior mapeado em memória), por isso o PSS cai menos que o Graphics. O `EGL mtrack` varia de 84 a 100 MB entre aberturas do app; compare `Gfx dev`.
- Menu sem mipmaps no aparelho: quadros seguidos do vídeo (`screenrecord`) não mostram cintilação nem blocos no céu.

## Arquivos não commitados (meus)
- `export_presets.cfg`: linha 134, `permissions/vibrate=true` (pedido da Trinca, aprovado pelo orquestrador).
- `scripts/ui/ui_helpers.gd`: `ROTATED_CACHE_LIMIT`, `clear_screen_caches()`, LRU no `_rotated_cache`.
- `scripts/game.gd`: `_change_scene(path)` e as 7 chamadas trocadas (start_level, start_endless, _show_loading, open_collection, go_to_menu, start_tutorial, go_to_map). Arquivo compartilhado com Ponte e Trinca.
- `scripts/ui/level_screen.gd`: `_back_arrow_cache` e `_back_arrow_texture()` deixaram de ser `static`. Arquivo compartilhado (Ponte, Trinca).
- `tests/probe_texture_memory.gd` (sonda; `--flush` simula a limpeza) e `tests/probe_transition_textures.gd` (capturas das transições). Fora da bateria.
- `tests/probe_pause_leave.gd`: diagnóstico (Level → Pausa → Sair duas vezes → mapa). Confirmou que o Sair funciona; no aparelho, os 2 toques precisam ficar a menos de 3 s.
- `docs/visual-reference/retention_fix/` (capturas).
- 5 `.import` NÃO versionados (`assets/ui/fx/combo_plate`, `hud/icon_pause`, `rewards/medal`, `speech/speech_bubble`, `tutorial/pointer_paw`): eu os tinha deixado comprimidos por engano no `--import` das 04:20; restaurei para lossless (`mode=0`). Os donos dos assets precisam versioná-los assim.
- Nunca entram em commit: `.codex/`, `.skills.json`, `tools/__pycache__/`, os worktrees `E:\Cartitas_w31_base` e `E:\Cartitas_apk`, `tests/cmp_images.gd` e `tests/alpha_scan.gd` (só no worktree base).

## Combinados com o time
- Só a Forja exporta/instala no Note9. Antes de usar adb: avisar a Lupa; nunca `adb kill-server` nem adb de outro caminho; não exportar enquanto outro agente usa o aparelho (o exportador Android consulta o adb e já derrubou o daemon da Lupa).
- Não contornar PIN/lock do aparelho. Ligar `svc power stayon true` só durante a medição e desligar depois.
- Não mexer na orientação salva do jogador no aparelho (medição em retrato).
- Não rodar `--import` nem export no `E:\Cartitas` enquanto houver Godot de outros agentes aberto: exporte de um worktree (`E:\Cartitas_apk`, ver comandos). Não usar `E:\Cartitas_wt_commit` (é do orquestrador).
- Keystore release: não gerar sem o usuário; senha só por variável de ambiente (`docs/android-release-signing.md`). `install -r` do APK debug preserva o save porque usa a keystore debug do Godot (mesmo SHA-256 do APK instalado).
- D1: heróis (`assets/ui/heroes/**`), cartas (`assets/cards/**`), expressões, `defeat_{archer,sacer,bunny,cat}`, `victory_bunny`, `loading_sheet*` ficam lossless.
- Trinca: save tem `version` (=2), `tutorial_done`, `hints_seen`, `final_art_unlocked`, `levels[id].{best_time,best_combo,attempts,medal,bonuses}`. Migração em `SaveManager.migrate`.
- Vitral faz o rodapé de versão e a linha Vibração nas Opções; a Forja não mexe em `settings_ui.gd`/`localizer.gd`.

## Armadilhas
- `icon_back` não pode ter `size_limit`: `level_screen.gd` recorta por `BACK_ARROW_REGION` em px da fonte, e a seta some.
- `get_image()` de textura VRAM precisa de `decompress()`; a folha do loading está fora da compressão por isso (e por ser arte de herói).
- Bateria headless: rodar em segundo plano (passa de 10 min). Falhas de layout/envelope e o SCRIPT ERROR de `test_gameplay_wave4.gd:97` em 08/12 12:50 eram trabalho em andamento de Ponte/Trinca (avisados), não da limpeza de caches.
- No mapa do aparelho, a câmera rola sozinha ao abrir: tire um screencap antes de tocar no pino.
- No tronco, a seta do HUD do Level abre a Pausa; o Sair pede 2 toques em até 3 s e vai para o mapa. Um screencap+pull entre os toques passa dos 3 s; use `adb shell "input tap X Y; sleep 0.6; input tap X Y"`.
- O export Android derruba a conexão Wi-Fi do adb: rode `adb connect 192.168.15.2:5555` depois. Com `MSYS_NO_PATHCONV=1`, passe caminhos ao adb como `E:/...`, não `/e/...`.
- Screencaps do aparelho saem em 1440x2960; a visualização reduz ×1,15. Menu do tronco (retrato): Continuar (747,1443), Iniciar (747,1679); Coleção no topo (991,115); seta do Level/mapa (90–110, 86–121).
- Capturas do menu: fixe `settings["menu_bg_index"]=0` e `seed()`, senão o fundo muda entre execuções.

## Comandos úteis
```bash
export MSYS_NO_PATHCONV=1
ADB="C:/Users/Ricardo/AppData/Local/Android/Sdk/platform-tools/adb.exe -s 192.168.15.2:5555"
# Memória: 3 amostras (TOTAL PSS, Graphics, EGL mtrack, Gfx dev, Native Heap)
$ADB shell dumpsys meminfo com.cartitas.clawandcrown
# Sonda de textura no PC (janela, GPU):
./Godot/Godot_v4.7-stable_win64_console.exe --path . --script res://tests/probe_texture_memory.gd -- 720x1480
./Godot/Godot_v4.7-stable_win64_console.exe --path . --script res://tests/probe_transition_textures.gd -- E:/Cartitas/docs/visual-reference/retention_fix
# Bateria:
./Godot/Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
# APK do tronco sem importar no E:\Cartitas: alinhar E:\Cartitas_apk ao HEAD, copiar
# (git diff --name-only + git ls-files --others --exclude-standard) do E:\Cartitas para lá e:
cd /e/Cartitas_apk && /e/Cartitas/Godot/Godot_v4.7-stable_win64_console.exe --headless --path . --export-debug "Android" build/android/ClawAndCrown-trunk-debug.apk
```
