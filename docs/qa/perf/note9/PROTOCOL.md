# Protocolo de medição: cartas 3D no Note9 (SM-N9600)

Escrito pela Forja em 2026-12-16, fase 1. Nada foi exportado nem instalado. A fase 2 só começa com o OK do orquestrador.

## Estado do aparelho em 2026-12-16

- `adb connect 192.168.15.12:5555`: conectado. `adb devices -l` lista `SM_N9600`, Android 10, tela física 1440x2960.
- App instalado: `com.cartitas.clawandcrown` 0.1.0 (code 1), DEBUGGABLE, firstInstallTime 2026-12-07 10:56:48, lastUpdateTime 2026-12-14 13:54:48.
- A assinatura é a mesma do APK de debug atual (`build/android/ClawAndCrown.apk`, certificado SHA-256 `265de023...cb421c`). Um novo export de debug pelo preset Android entra com `adb install -r` e mantém o save. O APK de release (`8dd9f9fa...`) NÃO pode ser instalado por cima: ele exigiria desinstalar.
- Bateria em 42%, sem carregar. Para medir, precisa estar acima de 50% e fora do carregador, porque o calor do carregamento antecipa o throttling.
- Renderer: `gl_compatibility` também no mobile. Somente arm64-v8a.

## Instrumento: sonda embutida, só no build de medição

Arquivo novo: `scripts/debug/perf_probe.gd`, autoload `PerfProbe` registrado por último em `project.godot`.

- No `_ready`, se `OS.has_feature("perf_probe")` for falso, ele chama `queue_free()` e não faz mais nada. No build normal, o custo é um nó criado e liberado no boot.
- A feature `perf_probe` só existe num preset novo, **Android Perf**: é uma cópia do preset Android (debug, mesmo package, mesmo keystore de debug) com `custom_features="perf_probe"` e `export_path="build/android/ClawAndCrown-perf.apk"`. O preset Android e os presets de PC ficam iguais.
- Alternativa sem preset novo: ativar pela extra de intent `command_line_params` do Godot (`am start ... --esa command_line_params --perf-probe`). Ela fica como plano B, porque deixaria o código ativável em qualquer build debuggable.

O que a sonda faz:

1. **Overlay** (CanvasLayer 128, canto superior esquerdo, só números e siglas, sem texto de jogador): fps de `Engine.get_frames_per_second()`, frame ms médio e máximo da última janela de 1 s, draw calls, `TEXTURE_MEM`, `VIDEO_MEM`, memória estática e o nome do estado. Dá para escondê-lo com dois toques no canto, para que as capturas de entrega saiam limpas.
2. **Roteiro automático**, a mesma sequência de `tests/capture_level_performance.gd`, mas como nó do jogo, sem editor:
   - Começa com `save_path` temporário (`user://perf_probe_save.json`) e um `ProgressManager` novo. Usa `settings.orientation = landscape`, giroscópio desligado e `LevelLoader.deterministic = true`. No fim, restaura tudo e apaga o save temporário. **O save do usuário nunca é lido para escrita nem gravado.**
   - Nível 8 (84 cartas), paisagem, na resolução nativa do aparelho.
   - Estados e tempos: `levels_board_idle` 10 s; `levels_zone_3_settled` 10 s; `levels_zone_6_settled` 10 s; `levels_select_and_flight` com a soma das janelas de 0,85 s das 7 seleções (6 de entrada mais a sétima, que é a do PC); Memória `memory_table_idle` 10 s, `memory_three_pairs_settled` 10 s e `memory_pair_flip` 1,5 s x 3 viradas.
   - Cada estado parado segue 4 passos:
     1. 3 s de assentamento.
     2. 10 s de amostra, entre `PERF_BEGIN` e `PERF_END`.
     3. `PERF_HOLD`: 5 s parado. É a janela em que o host roda o `dumpsys meminfo`, que gasta CPU e por isso fica fora da amostra de fps.
     4. Nos estados com captura, `PERF_SHOT`: 4 s com o overlay escondido, para o `screencap`.
   - O nível abre por `Game.start_level`, passando pela tela de loading, como o jogador faz. Memória abre por `Game.open_memory`. Uma 2ª LevelScreen entrando na árvore durante a medição gera `PERF_SCENE_RELOAD` e marca `reloads=` nas linhas. No ensaio, carregar o nível direto por `change_scene_to_file` (como faz `tests/capture_level_performance.gd`) recarregou a cena no meio da Zona com 6 cartas.
   - O roteiro começa sozinho a cada abertura do app. Cada rodada é: `am force-stop`, depois `am start`, esperar `PERF_DONE`. No fim, ele volta ao menu.
   - Toda abertura do jogo grava `menu_bg_index` no save real. Isso é comportamento normal do menu, e acontece antes de a sonda trocar o caminho do save.
3. **Log** por estado, impresso com `print` (aparece no logcat com a tag `godot`) e gravado em `user://perf_probe.log`:
   - `PERF_BEGIN <estado>` e `PERF_END <estado>`.
   - fps médio, mínimo e 1% low.
   - frame ms médio, p95 e máximo.
   - `TIME_PROCESS` médio, draw calls médio.
   - views `UPDATE_ALWAYS` médias e máximas, views novas e resizes, iguais às do script do PC.
   - `TEXTURE_MEM`, `VIDEO_MEM`, `OS.get_static_memory_usage()`.
   - Tamanho real da janela e temperatura da bateria lida pelo host.

## Coleta no host, durante cada estado parado

Comandos ad hoc, rodados do scratchpad (nada em `tools/`), com `MSYS_NO_PATHCONV=1`:

- `adb logcat -c` e depois `adb logcat -s godot:*`, que acompanha `PERF_BEGIN` e `PERF_END`.
- Em cada `PERF_END`: `dumpsys SurfaceFlinger --latency '<camada SurfaceView do jogo>'`. Ele guarda os últimos 128 frames, cerca de 2 s da amostra: são os tempos reais de apresentação, independentes do motor, como prova cruzada do fps da sonda.
- Em cada `PERF_HOLD`:
  - `dumpsys meminfo com.cartitas.clawandcrown`: anotar TOTAL PSS, Native Heap, Graphics, GL mtrack e EGL mtrack.
  - `dumpsys battery`: temperatura. Também `dumpsys thermalservice`.
- Em cada `PERF_SHOT`: `screencap -p /sdcard/<nome>.png`, depois `pull`.
- `dumpsys gfxinfo` só mede o thread de UI do Android (hwui). O jogo desenha por GL numa SurfaceView, então o gfxinfo não vê esses frames. Ele fica de fora, e o SurfaceFlinger cobre esse papel.

## Condições de bancada

- Bateria acima de 50%, fora do carregador, temperatura da bateria abaixo de 33 °C antes de cada rodada.
- Brilho fixo (automático desligado). `screen_off_timeout` aumentado só durante a medição e restaurado no fim, com o valor original anotado.
- Outros apps fechados. Wi-Fi ligado, porque o adb depende dele.
- Registrar a resolução de tela do One UI (HD+, FHD+ ou WQHD+), porque ela muda o tamanho do render. Registrar também se o Game Optimizing Service ou o Game Launcher está limitando o app, já que ele vem marcado como IS_GAME.
- **3 rodadas** completas do roteiro, com 3 min de resfriamento entre elas. A tabela mostra a mediana das rodadas, mais o pior mínimo.

## Entrega da fase 2, em `docs/qa/perf/note9/`

- `README.md`: tabela por estado, com fps médio, fps mínimo, 1% low, frame ms médio, p95 e pico, TIME_PROCESS, draw calls, views ALWAYS, PSS total, Graphics e GL mtrack, TEXTURE_MEM e temperatura. Inclui a comparação com o PC (`docs/qa/perf/README.md`) e as condições da bancada.
- `raw/run{1,2,3}/`: `perf_probe.log` (tirado com `adb exec-out run-as com.cartitas.clawandcrown cat files/perf_probe.log`), trecho do logcat, as saídas de meminfo e SurfaceFlinger.
- Capturas com `screencap -p` no aparelho seguido de `pull`, overlay escondido: `board_landscape.png`, `zone6_landscape.png` e `memory_landscape.png`.

## Sonda pronta (2026-12-16, aprovada pelo orquestrador)

- `scripts/debug/perf_probe.gd` escrito.
- `project.godot`: uma linha nova, `PerfProbe="*res://scripts/debug/perf_probe.gd"`, depois de `CardRender3D`.
- `export_presets.cfg`: `[preset.3]` Android Perf acrescentado no fim, com `runnable=false`, para não tirar do preset Android o deploy com um clique.
- Boot headless sem a feature: o PerfProbe existe no frame 0, some antes do frame 10 e não deixa nenhum CanvasLayer 128. Não aparece erro de script.
- Os presets 0 (Windows Desktop), 1 (Windows Slim) e 2 (Android) continuam com `custom_features=""`. Só o preset 3 tem `perf_probe`.
- Ensaio com janela no PC (2560x1440, RTX 5070), usando uma subclasse temporária no scratchpad que pula o gate: o roteiro completo rodou com `reloads=0`, 7 voos e os 7 estados medidos. O save real só recebeu o `menu_bg_index` do boot.

## Passos da fase 2

1. Confirmar com o orquestrador que o estado aprovado da Obsidiana está fechado.
2. A sonda, o autoload e o preset já estão prontos (seção acima).
3. Exportar o APK de debug com o preset Android Perf. Guardar o `ClawAndCrown.apk` atual como `.bak`, que já existe e será renovado.
4. Rodar `adb install -r` e conferir que o firstInstallTime continua 2026-12-07 10:56:48. Nunca desinstalar.
5. Rodar as 3 rodadas e coletar os dados e as capturas.
6. Reinstalar o APK de debug normal (sem a sonda) com `install -r`, para o aparelho voltar ao build do dia.
7. Escrever o README com a tabela e reportar.
