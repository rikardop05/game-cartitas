# Performance das cartas 3D no Note9 (SM-N9600)

Medição feita pela Forja em 2026-12-16, de 04:26 a 05:05. Protocolo em [PROTOCOL.md](PROTOCOL.md).

## Condições

- **Aparelho:** Samsung Galaxy Note9 SM-N9600 (Snapdragon 845 / Adreno 630), Android 10. Tela WQHD+ 1440x2960 a 60 Hz, render em paisagem a 2960x1440 (tamanho real da janela, conforme o log da sonda). Godot 4.7, renderer Compatibility (GLES3).
- **Build:** `build/android/ClawAndCrown-perf.apk`, preset Android Perf (debug com a feature `perf_probe`), 258 MB.
  - Exportado às 04:25, no estado aprovado: Zona com textura 3D estática, sway 2D e holo só no papel com intensidade 1,00.
  - Instalado com `install -r`; firstInstallTime 2026-12-07 10:56:48 preservado.
- **Cenário:** nível 8 (84 cartas) em paisagem e Memória (mesa 5, semente 20261216), num save temporário.
- **Bancada:** sem cabo. A bateria começou em 51% e desceu a 37%; a temperatura da bateria ficou entre 31,6 e 33,4 °C. No fim da rodada 4, `thermalservice` marcava Thermal Status 0 (CPU 42,3 °C, pele 34,1 °C), sem throttling.
  - Entre rodadas, o app ficou parado por 2,5 a 3 min para resfriar.
  - **Desvio do protocolo:** a bateria ficou abaixo de 50% a partir da rodada de aquecimento. O modo de economia da Samsung só entra perto de 15 a 20%, e as 5 rodadas deram números coerentes entre si.
- **Rodadas:**
  - A tabela usa as rodadas 2, 3 e 4 (completas: sonda, meminfo e SurfaceFlinger).
  - A rodada 0 (aquecimento) e a rodada 1 têm só fps, porque o coletor do host perdeu o meminfo nelas. Elas ficam como conferência.
  - Valores da tabela: mediana das 3 rodadas. O FPS mínimo e o frame pico são o pior valor entre elas.
- **Como medir:**
  - FPS, frame ms, TIME_PROCESS e draw calls vêm da sonda: intervalos entre frames, 10 s por estado parado, janelas de 0,85 s por voo, 1,5 s por virada.
  - Memória: `dumpsys meminfo` numa pausa de 5 s logo depois de cada amostra, no mesmo estado.
  - FPS SurfaceFlinger: `dumpsys SurfaceFlinger --latency` dos últimos 128 frames apresentados, como prova cruzada fora do motor.

## Tabela por estado

| Estado | FPS médio | FPS mín. (pior) | 1% low | Frame ms p95 | Frame ms pico (pior) | TIME_PROCESS ms | Draw calls | Views ALWAYS máx. | PSS total MB | Native Heap MB | Graphics MB | EGL mtrack MB | GL mtrack MB | TEXTURE_MEM MB | FPS SurfaceFlinger |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Níveis: tabuleiro parado | 59,7 | 28,1 | 34,4 | 22,3 | 35,6 | 23,8 | 188 | 0 | 427 | 168 | 191 | 84 | 0,6 | 193 | 59,5 |
| Níveis: Zona com 3 cartas | 59,8 | 30,3 | 37,8 | 22,5 | 33,0 | 23,0 | 190 | 0 | 403 | 146 | 188 | 84 | 0,6 | 193 | 60,0 |
| Níveis: Zona com 6 cartas | 58,2 | 6,2 | 19,6 | 23,0 | 161,7 | 36,5 | 191 | 0 | 407 | 146 | 192 | 84 | 0,6 | 196 | 59,0 |
| Níveis: seleção e voo (7 voos) | 59,3 | 11,7 | 22,6 | 22,1 | 85,8 | 33,5 | 198 | 0 | – | – | – | – | – | 196 | – |
| Memória: mesa parada | 60,0 | 31,0 | 41,4 | 19,9 | 32,2 | 19,8 | 23 | 0 | 410 | 149 | 184 | 84 | 0,6 | 175 | 60,0 |
| Memória: 3 pares resolvidos | 59,9 | 4,5 | 40,2 | 20,0 | 223,8 | 20,0 | 44 | 2 | 412 | 152 | 182 | 84 | 0,6 | 192 | 60,0 |
| Memória: virada de par (3x) | 47,8 | 5,8 | 6,0 | 26,8 | 173,2 | 156,8 | 62 | 3 | – | – | – | – | – | 202 | – |

Os estados de voo e virada são janelas curtas logo depois de cada ação, sem pausa para o meminfo. A memória deles é a do estado parado mais próximo.

### Por rodada (fps médio / mín. / 1% low)

| Estado | Aquec. | R1 | R2 | R3 | R4 |
|---|---|---|---|---|---|
| Tabuleiro parado | 59,7 / 34,2 / 37,5 | 59,7 / 32,6 / 34,7 | 59,8 / 28,1 / 34,4 | 59,7 / 30,1 / 33,9 | 59,6 / 32,6 / 35,5 |
| Zona com 3 | 59,8 / 29,6 / 38,1 | 59,6 / 33,4 / 37,0 | 59,8 / 30,3 / 36,5 | 59,6 / 34,3 / 37,8 | 59,8 / 34,3 / 38,3 |
| Zona com 6 | 57,9 / 6,1 / 17,4 | 57,8 / 5,7 / 17,2 | 58,2 / 6,6 / 19,6 | 58,6 / 6,2 / 19,8 | 57,6 / 6,4 / 17,9 |
| Seleção e voo | 57,9 / 8,9 / 15,0 | 58,6 / 10,2 / 20,9 | 59,1 / 11,7 / 22,5 | 59,3 / 13,7 / 22,6 | 59,4 / 14,8 / 26,4 |
| Memória mesa | 60,0 / 43,8 / 44,9 | 60,0 / 28,1 / 35,6 | 60,0 / 44,2 / 44,9 | 60,0 / 31,0 / 41,4 | 60,0 / 32,7 / 40,5 |
| Memória 3 pares | 59,9 / 41,4 / 42,9 | 60,1 / 36,8 / 40,5 | 59,9 / 44,0 / 45,5 | 60,0 / 35,2 / 40,2 | **44,0 / 4,5 / 5,6** |
| Memória virada | 48,2 / 6,0 / 6,0 | 48,3 / 5,0 / 5,3 | 47,8 / 6,0 / 6,0 | 48,4 / 5,9 / 6,0 | 45,2 / 5,8 / 6,2 |

## Leitura

1. **A correção das cartas 3D vale também no celular.**
   - Nos estados de Níveis, a média fica entre 58 e 60 fps e o SurfaceFlinger confirma de 59 a 60 fps apresentados.
   - Há 0 SubViewports em `UPDATE_ALWAYS` em todos os estados de Níveis, inclusive durante os 7 voos.
   - O pool ficou em 4 views do começo ao fim, sem view criada nem redimensionada.
   - Antes da correção, o PC caía a 21 fps com 6 cartas na Zona. O Note9 sustenta 58,2.
2. **Frame típico.** O p95 fica em 22 a 23 ms nos Níveis e 20 ms na Memória. A maior parte dos frames está no vsync de 16,7 ms, com uma cauda de frames que perdem um vsync (um frame em 33 ms). O 1% low dos estados parados fica entre 34 e 41 fps.
3. **Engasgos pontuais.** Eles não mudam a média, mas aparecem no mínimo e no 1% low:
   - **Zona com 6 cartas, parada: um frame de 160 a 165 ms em todas as rodadas** (também no PC, 166 a 232 ms no ensaio). No logcat, ele coincide com o mascote voltando ao humor IDLE (`mascot.gd:223` → `set_mood` → `_apply_mood_look` → `_sync_rig`). Nesse instante saem 8 avisos `No Bone2D children` com backtrace completo no logcat. O candidato é a troca de expressão do mascote mais o rig. Fica para o dono do mascote investigar; não é custo da carta 3D.
   - **Virada de par na Memória: cerca de 170 ms por virada** (1% low 6 fps, TIME_PROCESS médio 157 ms, até 3 views ALWAYS durante a virada). A virada usa views ao vivo do pool pré-aquecido, então o custo provável é o primeiro render da face nova na view, ou o upload da textura da arte. No PC o mínimo da virada era 30 fps; no Note9 cai para cerca de 6. É o ponto mais visível para o jogador.
   - **Voos: a carta do baleia (5ª seleção) teve pico de 68 a 86 ms nas 3 rodadas.** As outras ficaram em 21 a 37 ms. O tempo síncrono de `_on_card` foi de 13 a 41 ms por seleção.
   - **Rodada 4, Memória com 3 pares:** média de 44 fps, TIME_PROCESS de 87 ms e cerca de 50 MB a mais de TEXTURE_MEM. Isso não se repetiu nas outras 4 rodadas e foi tratado como outlier; a mediana não é afetada.
4. **Memória.**
   - PSS total de 403 a 427 MB.
   - Graphics de 182 a 192 MB. Desse total, EGL mtrack (buffers da superfície) fica em 84 MB e GL mtrack em 0,6 MB, porque o driver Adreno não reporta texturas nessa linha.
   - Native Heap de 146 a 168 MB.
   - O `TEXTURE_MEM` do Godot fica entre 175 e 202 MB.
   - Não há crescimento entre estados nem entre rodadas, exceto o outlier da rodada 4.

## Capturas (screencap da rodada 2, overlay escondido, 2960x1440)

- Tabuleiro: [board_landscape.png](board_landscape.png)
- Zona com 6 cartas: [zone6_landscape.png](zone6_landscape.png)
- Memória (referência): [memory_landscape.png](memory_landscape.png)

## Tamanho do APK

O APK perf e o debug normal têm 258 MB cada; o debug de 14/12 tinha 191 MB. Não há nenhuma entrada de `art_src` no APK. Os 67 MB a mais vêm de assets novos desde 14/12:

| Asset | Tamanho |
|---|---:|
| `world_map_tall.png` (sem compressão VRAM) | 12,5 MB |
| `final_art_2.png` (sem compressão VRAM) | 11,1 MB |
| Texturas da moldura 3D (`frame_normal`, `frame_orm`, `frame_albedo`, `frame_lit`) | 14 MB |
| Fundos dos níveis 16, 21, 26 e da Memória (paisagem e retrato) | cerca de 12 MB |
| Músicas novas | 5 MB |

`world_map_tall` e `final_art_2` são candidatos à compressão VRAM da W3.

## Estado final do aparelho

- O preset Android normal foi exportado (`build/android/ClawAndCrown.apk`, 05:07, mesma assinatura 265de023...cb421c) e reinstalado com `install -r` às 05:08.
- O APK de 14/12 ficou em `ClawAndCrown.apk.bak`.
- firstInstallTime continua 2026-12-07 10:56:48.
- O app abriu no menu em retrato, com Continue, sem overlay e sem nenhuma linha PERF no logcat.
- O `perf_probe.log` foi apagado do aparelho; `save.json` ficou intacto.
- O primeiro boot depois do install levou cerca de 40 s no loading, porque o cache de shaders é refeito.

## Dados brutos

`raw/run0_warmup`, `raw/run1` … `raw/run4`. Cada pasta tem o `perf_probe.log` da sonda, o logcat da tag godot e, nas rodadas 2 a 4, `meminfo_<estado>.txt`, `sf_<estado>.txt` (SurfaceFlinger), bateria por estado e `thermalservice` no início e no fim.
