# Note9, terceira rodada: sombras, máscaras bakeadas, loading por tempo e malhas da virada em cache

Medição feita pela Forja em 2026-12-16, de 21:59 a 22:27. O protocolo é o mesmo ([../PROTOCOL.md](../PROTOCOL.md)); a referência é a [rodada 2](../round2/README.md) (mediana das rodadas R1, R2 e R5 de lá).

## Build

- Código: branch `feat/card-3d-layers` no commit 1ce6c20, árvore limpa. Não editei nenhum arquivo do projeto.
- Novidades desde a rodada 2, conforme o orquestrador:
  - sombras das cartas com blur mais rápido, preparadas sobre as texturas 3D (faces antes do prewarm do LevelScreen);
  - máscaras de papel bakeadas;
  - animação do loading por tempo;
  - cache das malhas da virada da Memória.
- `build/android/ClawAndCrown-perf.apk` (preset Android Perf), exportado às 21:59: 258,4 MB, sem `art_src`. Os `.gdc` têm o horário do export.
- Instalado com `install -r` às 22:00:22; firstInstallTime 2026-12-07 10:56:48 preservado.

## Condições

- Note9 SM-N9600, Android 10, render em paisagem a 2960x1440. **O IP mudou para 192.168.15.11** (o 192.168.15.12 recusou; achei o novo pelo `adb mdns services`).
- Sem cabo em todas as rodadas (status 3, descarregando).
- Antes de cada rodada: app fora de foco por 3 min e bateria abaixo de 33 °C.

| Rodada | Início | Bateria (nível) | Bateria (temp. início → fim) | CPU no fim | Pele no fim | Thermal Status | Uso |
|---|---|---|---|---|---|---|---|
| Aquecimento | 22:01 | 48 → 47% | 27,5 → 28,5 °C | 37,8 °C | 30,4 °C | 0 | conferência (refaz o cache de shaders) |
| R1 | 22:07 | 46 → 45% | 28,7 → 29,5 °C | 38,6 °C | 31,2 °C | 0 | **tabela** |
| R2 | 22:12 | 44 → 43% | 29,6 → 30,2 °C | 37,7 °C | 31,5 °C | 0 | **tabela** |
| R3 | 22:18 | 42 → 41% | 30,1 → 30,7 °C | 38,6 °C | 32,1 °C | 0 | **tabela** |
| Loading com vídeo | 22:21 | 41 → 39% | 30,9 → 31,9 °C | 40,4 °C | 33,2 °C | 0 | só para o tempo do loading |

- A bateria ficou abaixo dos 50% do protocolo durante toda a sessão, mas acima dos 30% exigidos para esta rodada.
- As 3 rodadas da tabela estão completas: 7 voos, meminfo e SurfaceFlinger em todos os estados, sem nenhuma anomalia.
- A rodada com vídeo começou só 45 s depois da R3; ela serve apenas para cronometrar o loading.

## Rodada 2 x rodada 3 (mediana)

| Estado | FPS médio | FPS mín. (pior) | 1% low | Frame ms p95 | Frame pico (pior) | Frame pico (mediana) | TIME_PROCESS ms | PSS MB | Graphics MB |
|---|---|---|---|---|---|---|---|---|---|
| Tabuleiro parado | 59,7 → 59,6 | 27,9 → 15,3 | 34,5 → 36,5 | 22,2 → 22,1 | 35,8 → 65,2 | 35,0 → 32,1 | 24,1 → 23,0 | 415 → **466** | 183 → **237** |
| Zona com 3 cartas | 59,7 → 58,9 | 16,7 → 21,3 | 37,2 → 32,7 | 22,2 → 22,7 | 60,0 → 46,9 | 34,4 → 32,4 | 23,5 → 24,9 | 396 → **458** | 181 → **235** |
| Zona com 6 cartas | 59,7 → 59,5 | 26,5 → 27,4 | 36,4 → 33,6 | 22,4 → 22,9 | 37,8 → 36,5 | 35,9 → 35,1 | 22,9 → 25,0 | 399 → **462** | 185 → **239** |
| Seleção e voo (7 voos) | 59,7 → 59,4 | 14,8 → 12,8 | 27,2 → 26,1 | 22,5 → 22,0 | 67,6 → 78,0 | 64,8 → 67,8 | 33,2 → 30,7 | – | – |
| Memória: mesa parada | 60,0 → 60,0 | 29,7 → 19,0 | 43,1 → 43,5 | 19,8 → 20,2 | 33,6 → 52,5 | 24,4 → 25,3 | 19,6 → 19,4 | 408 → **435** | 190 → **212** |
| Memória: 3 pares | 60,0 → 60,0 | 40,2 → 29,7 | 43,7 → 40,1 | 20,1 → 20,2 | 24,9 → 33,6 | 24,1 → 28,5 | 19,5 → 20,4 | 409 → **440** | 189 → **215** |
| **Memória: virada de par (3x)** | 52,7 → **57,1** | 8,7 → **13,2** | 9,4 → **14,3** | 27,4 → **20,8** | 115,0 → **76,0** | 115,0 → **73,4** | 76,3 → **48,6** | – | – |

- O "Frame pico (pior)" mais alto no tabuleiro (65,2 ms na R1) e na mesa da Memória (52,5 ms na R3) é um frame isolado por rodada. A mediana do pico está igual à da rodada 2.
- Views em `UPDATE_ALWAYS`: 0 em todos os estados parados e nos voos; até 2 durante a virada, igual à rodada 2. O pool ficou fixo em 4 views.
- **SurfaceFlinger:** 59 a 60 fps apresentados nos estados parados.

### Memória por componente (mediana, MB)

| Estado | PSS | Native Heap | Gfx dev | EGL mtrack | Graphics | TEXTURE_MEM (Godot) |
|---|---|---|---|---|---|---|
| Tabuleiro parado | 415 → 466 | 155 → 148 | **99 → 153** | 84 → 84 | 183 → 237 | 193 → 193 |
| Zona com 3 | 396 → 458 | 147 → 145 | **96 → 151** | 84 → 84 | 181 → 235 | 193 → 193 |
| Zona com 6 | 399 → 462 | 146 → 145 | **100 → 155** | 84 → 84 | 185 → 239 | 196 → 196 |
| Memória: mesa | 408 → 435 | 149 → 148 | **106 → 127** | 84 → 84 | 190 → 212 | 186 → 186 |
| Memória: 3 pares | 409 → 440 | 151 → 150 | **105 → 131** | 84 → 84 | 189 → 215 | 203 → 203 |

O aumento está todo em **Gfx dev**, memória de GPU do driver: +54 MB nos Níveis e +21 a 26 MB na Memória. O contador `TEXTURE_MEM` do Godot não mudou, então essa memória não é textura que o Godot contabiliza. Os candidatos são render targets usados no preparo das sombras sobre as texturas 3D, ou o bake das máscaras, que não são liberados depois. Na rodada 3, o `buffer_mib` da sonda subiu de 11,9 para 15,7 MB, o que não explica o resto.

## Piores frames

### Voos: pior frame por seleção (ms)

| Seleção | Rodada 2 (R1 / R2 / R5) | Rodada 3 (R1 / R2 / R3) |
|---|---|---|
| 1ª wolf | 22,8 / 26,3 / 26,6 | 28,1 / 24,4 / 35,0 |
| 2ª boar | 24,2 / 22,6 / 23,3 | 20,4 / 29,7 / 25,4 |
| 3ª heart | 21,3 / 29,3 / 24,1 | 28,5 / 27,7 / 25,2 |
| 4ª cat | 26,8 / 26,9 / 26,6 | 21,8 / 28,1 / 30,3 |
| 5ª owl | 26,0 / 21,9 / 31,3 | 24,5 / 25,3 / 25,8 |
| **6ª whale** | 67,6 / 63,5 / 64,8 | **65,6 / 67,8 / 78,0** |
| 7ª gem | 23,5 / 27,2 / 24,3 | 25,3 / 27,4 / 23,6 |

O aquecimento também deu 77,9 ms na whale.

### Por rodada (fps médio / mín. / 1% low / pico ms)

| Estado | R1 | R2 | R3 | Aquec. |
|---|---|---|---|---|
| Tabuleiro parado | 59,4 / 15,3 / 30,4 / 65,2 | 59,6 / 31,9 / 37,1 / 31,4 | 59,9 / 31,2 / 36,5 / 32,1 | 59,1 / 22,7 / 29,4 / 44,2 |
| Zona com 3 | 58,9 / 21,3 / 27,2 / 46,9 | 58,9 / 30,8 / 32,7 / 32,4 | 59,6 / 34,3 / 38,8 / 29,1 | 59,6 / 31,1 / 36,0 / 32,1 |
| Zona com 6 | 59,5 / 28,5 / 32,0 / 35,1 | 59,3 / 28,5 / 34,6 / 35,1 | 59,6 / 27,4 / 33,6 / 36,5 | 58,9 / 25,0 / 28,6 / 40,0 |
| Seleção e voo | 60,0 / 15,2 / 26,7 / 65,6 | 59,4 / 14,7 / 26,1 / 67,8 | 58,8 / 12,8 / 22,8 / 78,0 | 59,5 / 12,8 / 24,2 / 77,9 |
| Memória mesa | 60,0 / 40,0 / 44,1 / 25,0 | 60,0 / 39,5 / 43,5 / 25,3 | 59,9 / 19,0 / 36,0 / 52,5 | 59,9 / 36,6 / 41,9 / 27,4 |
| Memória 3 pares | 60,0 / 29,7 / 38,5 / 33,6 | 60,0 / 42,7 / 44,4 / 23,4 | 60,0 / 35,1 / 40,1 / 28,5 | 60,0 / 43,4 / 45,7 / 23,1 |
| Memória virada | 56,6 / 13,2 / 13,4 / 76,0 | 58,8 / 15,2 / 20,3 / 65,8 | 57,1 / 13,6 / 14,3 / 73,4 | 57,3 / 14,1 / 14,7 / 70,8 |

## Loading

### Como foi medido

A sonda não registra o loading, e o projeto não podia ser editado. A medição foi toda pelo lado do PC:

- **Frames (R1, R2, R3 e aquecimento):**
  - Durante cada loading, o PC lê `dumpsys SurfaceFlinger --latency` da superfície do jogo a cada ~0,8 s e junta os frames apresentados. O SurfaceFlinger guarda os últimos 128 frames, então as leituras se sobrepõem.
  - O logcat roda com `-v monotonic`, no mesmo relógio do SurfaceFlinger. Assim, as marcas da sonda caem na mesma linha do tempo dos frames.
  - **Nível 8:** a janela começa em PERF_READY + 3,0 s, quando a sonda chama `Game.start_level`, e termina no PERF_BOARD.
  - **Memória:** a janela começa no fim da linha de seleção e voo + 1,0 s, quando a sonda chama `Game.open_memory`.
- **Tempo na tela (rodada com vídeo):**
  - `screenrecord` dos dois loadings: `raw/run_loading_rec/load_level.mp4` e `load_memory.mp4`, reduzidos a 360x740 com os tempos de frame preservados.
  - Cronometrei do primeiro frame da tela de loading até o primeiro frame do nível, pela mudança de cena no vídeo.

### Nível 8 (84 cartas)

| | Aquec. | R1 | R2 | R3 | Vídeo | Mediana R1–R3 |
|---|---|---|---|---|---|---|
| Tempo de loading (do `start_level` ao nível na tela) | 8,9 s | 8,5 s | 8,5 s | 8,6 s | 8,6 s na tela | **8,5 s** |
| Pior frame | 1568 ms | 1434 ms | 1534 ms | 1567 ms | 1517 ms | **1534 ms** |
| Frames acima de 100 ms | 36 | 36 | 36 | 36 | – | **36** |

O loading tem sempre o mesmo desenho, que se repete nas 4 rodadas e no vídeo:

1. **0 a 1,3 s:** a tela de loading aparece e anima a 60 fps.
2. **Em ~1,3 s:** um congelamento de **1,4 a 1,6 s**. A animação para por completo; é o pior frame do loading.
3. **Em ~2,8 s:** outro frame de 450 a 480 ms.
4. **De ~3,2 a ~8,1 s (cerca de 5 s):** o jogo apresenta **um frame a cada 150 ms**, ou seja, cerca de 6,7 fps. A animação, agora por tempo, continua avançando, mas aos saltos.
5. **Em ~8,1 s:** um frame de 320 a 380 ms na troca para o nível, e o nível aparece com o banner de intro.

O trecho de 150 ms bate com `_prewarm_level_shadows(spread)` em `scripts/ui/level_screen.gd:837`. Ele cede um frame quando passa de 12 ms, mas só confere isso depois de cada `UiHelpers.shadow_texture`. Se uma sombra sozinha custa ~150 ms no Note9, cada frame do loading leva isso: são cerca de 33 frames, ou seja, umas 33 sombras. Os congelamentos de 1,5 s e de 0,46 s devem ser os passos síncronos do loading, como o `prewarm_start` das 16 faces 3D e a instância do LevelScreen. O probe não separa esses passos e eu não instrumentei o código. A tela de loading guarda os tempos em `Game.last_loading_resource_seconds`, `last_loading_prewarm_seconds` e `last_loading_total_seconds`, mas nada os imprime no log.

### Memória

| | Aquec. | R1 | R2 | R3 | Mediana |
|---|---|---|---|---|---|
| Do `open_memory` à tela de seleção de mesas | 0,7 s | 0,70 s | 0,70 s | 0,75 s | **0,70 s** |
| Pior frame | 467 ms | 450 ms | 433 ms | 483 ms | **450 ms** |

- A Memória **não passa pela tela de loading**.
- Depois do `open_memory`, vem um frame de ~230 ms e então **um frame cinza vazio fica na tela por ~450 ms**, antes de a seleção de mesas aparecer. O frame cinza aparece no vídeo; como a sonda chama `Game.open_memory`, o mesmo caminho do jogador, o jogador deve vê-lo também.
- A abertura da mesa 5 (`start_table`) veio logo depois, sem nenhum frame acima de 50 ms.

## Leitura

1. **Virada de par da Memória: mais uma melhora grande.** O pico caiu de 115 para 73 ms na mediana (65,8 a 76,0 ms por rodada). O 1% low subiu de 9,4 para 14,3 fps, a média da janela de 52,7 para 57,1 fps e o TIME_PROCESS de 76 para 49 ms. Ainda há um frame de ~70 ms por virada, contra cerca de 170 ms na primeira medição.
2. **6ª seleção (whale): não mudou.** Foram 65,6 / 67,8 / 78,0 ms, contra 64 a 68 ms na rodada 2. Continua sendo a única carta com pico acima de 35 ms nos voos.
3. **Zona 6, tabuleiro e mesa da Memória: sem regressão de fps.** Média, p95 e mediana do pico ficam iguais às da rodada 2. Os picos isolados de 65 ms (tabuleiro, R1) e 52 ms (mesa, R3) não se repetem nas outras rodadas.
4. **Memória do processo: regressão.** O PSS subiu cerca de 50 MB nos Níveis (415 → 466) e 30 MB na Memória, todo em Gfx dev (memória de GPU), fora do `TEXTURE_MEM` do Godot. Vale o dono das sombras e das máscaras conferir se algum render target ou imagem intermediária fica vivo depois do preparo.
5. **Loading do nível: 8,5 s, com congelamento de 1,5 s e ~5 s a 6,7 fps.** É o ponto mais visível desta rodada.
   - O congelamento de 1,5 s deixa a tela de loading parada.
   - Os ~5 s seguintes andam aos saltos, porque cada passo do preparo das sombras custa ~150 ms no Note9, contra o orçamento de 12 ms do código.
   - Caminhos possíveis: checar o orçamento dentro do blur, ou fatiar cada sombra; ou mover o preparo para uma thread ou para o PC (sombras bakeadas como as máscaras).
6. **Loading da Memória: 0,7 s, mas com um frame cinza de ~450 ms** entre o nível e a seleção de mesas.
7. **Térmica:** Thermal Status 0 em todas as rodadas, sem throttling.

## Capturas (screencap da R1, overlay escondido, 2960x1440)

- Tabuleiro: [board_landscape.png](board_landscape.png)
- Zona com 6 cartas: [zone6_landscape.png](zone6_landscape.png)
- Memória: [memory_landscape.png](memory_landscape.png)

## Estado final do aparelho

- O preset Android normal foi reexportado às 22:25, do mesmo código e sem a feature `perf_probe`.
  - Arquivo: `build/android/ClawAndCrown.apk`, 258,4 MB.
  - Assinatura debug 265de023...cb421c, conferida com apksigner. Não usei o release.
- Reinstalado com `install -r` às 22:26:05; firstInstallTime continua **2026-12-07 10:56:48**.
- O `perf_probe.log` foi apagado. Em `files/` ficaram só `save.json`, `save.json.bak` e `shader_cache`.
- O app abriu no menu em retrato, com Continue, sem overlay e com 0 linhas PERF no logcat. O celular não bloqueou em nenhum momento.

## Dados brutos

`raw/run0_warmup`, `raw/run1`, `raw/run2`, `raw/run3`, `raw/run_loading_rec`. Cada pasta tem:

- `perf_probe.log` (sonda) e `logcat.txt` (tag godot, relógio monotônico);
- `meminfo_<estado>.txt`, `sf_<estado>.txt` e `battery_<estado>.txt`;
- `sfpoll_load_level.txt` e `sfpoll_load_memory.txt` (SurfaceFlinger durante os loadings);
- `thermal_start.txt` e `thermal_end.txt`.

A `raw/run_loading_rec` também tem os dois vídeos.
