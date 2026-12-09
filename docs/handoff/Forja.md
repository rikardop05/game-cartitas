# Handoff — Forja (Build & Performance) — 2026-12-08

Papel: W0.4 e Onda 3 (W3.1–W3.6, W3.8, W3.9) de `docs/plan-qa-report-2026-12.md`. A Forja é a ÚNICA que exporta e instala APK no Note9 neste ciclo; os outros pedem a ela.

## Estado FINAL da etapa no PC (atualizado após o commit a6c2aa0) — PAUSA até o usuário voltar com o Note9
- **Tudo commitado (a6c2aa0 e anteriores):** W0.4, W3.1 (VRAM, 373ec49), limpeza de caches entre telas, W3.2/W3.3/W3.9, W3.4/W3.5, W3.8 (`docs/qa/armeabi-v7a-evaluation-2026-12.md`: sem 32 bits, O-32), silhuetas dos cartões bloqueados (O-34: `tools/make_collection_silhouettes.gd` + `assets/ui/collection/silhouettes/`), correção do `blit_rect` (O-36: `UiHelpers._editable_image` decodifica o atlas antes do `get_region`; a sombra da seta de voltar do Level voltou; capturas em `docs/visual-reference/back_arrow_shadow/`, script `tests/capture_level_hud_back.gd`). Não há arquivos meus pendentes de commit.
- **Números (Note9, W3.1 + limpeza, retrato):** Coleção 125,6 MB Graphics / 304,8 PSS (base 175,6 / 393,9); meta O-26 ≤120 MB de Graphics aceita com 125,6 por ora (O-31). Detalhes em `docs/qa/memory-baseline-2026-12.md`.
- **Native Heap +52 MB no Level (diag2 17:43 → tronco):** investigado no PC, sem culpado no código (CRC do APK, memória estática igual, gerador/fallback +0,2 MB). Hipótese: variância do aparelho; só se fecha no aparelho.
- **APK instalado hoje no Note9:** `E:\Cartitas_apk\build\android\ClawAndCrown-w31-diag2.apk` (17:43). Ele NÃO tem as silhuetas nem a correção do `blit_rect`.
- **Estado deixado no aparelho (restaurar):** orientação do jogo em RETRATO (era paisagem) e `svc power stayon` LIGADO (desligar).
- **Worktrees:** `E:\Cartitas_apk` (build; sincronizar com o tronco antes de exportar: copiar arquivos não `.import` e sobrepor os `.import`), `E:\Cartitas_w31`, `E:\Cartitas_w31_base` (nunca em commit). `E:\Cartitas_wt_commit` é do orquestrador.

## ITENS DE APARELHO (só quando o usuário devolver o Note9 e o orquestrador liberar; avisar a Lupa antes do adb)
1. **Medição O-34 + Native Heap:** exportar do MESMO estado do tronco dois APKs (com e sem a troca das silhuetas; reverter a troca só no `E:\Cartitas_apk`), 2 aberturas cada, mesma sequência (menu frio → mapa → Level 9 → Pausa/Sair → mapa → menu → Coleção), sem trocar a orientação no meio; comparar medianas. Resultado vai para `docs/qa/memory-baseline-2026-12.md` (seção das silhuetas está como "PENDENTE").
2. **Instalar o APK do tronco atual** (a6c2aa0) e deixá-lo instalado; reconectar o adb após o export (`adb connect 192.168.15.2:5555`).
3. **Restaurar:** orientação do jogo para PAISAGEM (Opções, seta de orientação; mesma permissão da Lupa) e `svc power stayon false`.
4. Itens da Lupa no aparelho (ela decide): cintilação/ETC2 do W3.1, fim de fase, carta de herói, vibração, tutorial/W4.x.

## Histórico anterior (já resolvido; mantido por contexto)
- W3.1: aprovado pela Lupa (`docs/qa/review_W3.1_compression_r1.md`, `..._r2.md`).
- Correção da retenção entre telas: `UiHelpers.clear_screen_caches()` + `Game._change_scene(path)` nos 7 pontos de troca; `_back_arrow_cache` do Level é membro da instância. Capturas em `docs/visual-reference/retention_fix/`.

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

## Arquivos que estavam não commitados (histórico; hoje tudo está no a6c2aa0, exceto o que a lista "Nunca entram" cobre)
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
- `AtlasTexture.get_image()` sobre textura VRAM imprime "Cannot blit_rect in compressed image formats" (get_region usa blit). Use `UiHelpers._editable_image` (decodifica o atlas antes de cortar).
- Godot do PC: `E:/Cartitas/Godot/Godot_v4.7-stable_win64_console.exe`; para testes use `APPDATA=$TEMP/forja_ud` (user:// isolado, não toca o save real).
- `icon_back` não pode ter `size_limit`: `level_screen.gd` recorta por `BACK_ARROW_REGION` em px da fonte, e a seta some.
- `get_image()` de textura VRAM precisa de `decompress()`; a folha do loading está fora da compressão por isso (e por ser arte de herói).
- Bateria headless: rodar em segundo plano (passa de 10 min). Falhas de layout/envelope e o SCRIPT ERROR de `test_gameplay_wave4.gd:97` em 08/12 12:50 eram trabalho em andamento de Ponte/Trinca (avisados), não da limpeza de caches.
- No mapa do aparelho, a câmera rola sozinha ao abrir: tire um screencap antes de tocar no pino.
- No tronco, a seta do HUD do Level abre a Pausa; o Sair pede 2 toques em até 3 s e vai para o mapa. Um screencap+pull entre os toques passa dos 3 s; use `adb shell "input tap X Y; sleep 0.6; input tap X Y"`.
- O export Android derruba a conexão Wi-Fi do adb: rode `adb connect 192.168.15.11:5555` depois (IP desde 09/12; o .2 antigo não responde; se mudar de novo, `adb mdns services` mostra o novo). Com `MSYS_NO_PATHCONV=1`, passe caminhos ao adb como `E:/...`, não `/e/...`.
- Screencaps do aparelho saem em 1440x2960; a visualização reduz ×1,15. Menu do tronco (retrato): Continuar (747,1443), Iniciar (747,1679); Coleção no topo (991,115); seta do Level/mapa (90–110, 86–121).
- Capturas do menu: fixe `settings["menu_bg_index"]=0` e `seed()`, senão o fundo muda entre execuções.

## Comandos úteis
```bash
export MSYS_NO_PATHCONV=1
ADB="C:/Users/Ricardo/AppData/Local/Android/Sdk/platform-tools/adb.exe -s 192.168.15.11:5555"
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
