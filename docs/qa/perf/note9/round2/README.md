# Note9, segunda rodada: correções do mascote e da virada da Memória

Medição feita pela Forja em 2026-12-16, de 09:59 a 10:44. O protocolo é o mesmo da primeira rodada ([../PROTOCOL.md](../PROTOCOL.md)); a referência "antes" é a [primeira rodada](../README.md) (mediana das rodadas 2, 3 e 4 de lá).

## O que mudou no build

- `build/android/ClawAndCrown-perf.apk` (preset Android Perf), reexportado às 09:59. Ele contém:
  - a correção do mascote em `scripts/ui/mascot.gd`;
  - a correção da virada da Memória em `scripts/ui/cards/card_3d.gd`.
- Conferi que os `.gdc` dos dois scripts no APK têm o horário do export. O APK continua com 258 MB e sem nenhuma entrada de `art_src`.
- Instalado com `install -r` às 09:59:56; firstInstallTime 2026-12-07 10:56:48 preservado.

## Condições

- **Aparelho:** Note9 SM-N9600, Snapdragon 845 / Adreno 630, Android 10. Render em paisagem a 2960x1440, Godot 4.7 Compatibility.
- **Cenário:** igual ao da primeira rodada.
  - Nível 8 com 84 cartas, modo determinístico, em paisagem.
  - Memória na mesa 5, semente 20261216.
  - Save temporário; o `save.json` do usuário não é tocado.
- **Sem cabo** em todas as rodadas (status 3, descarregando).

| Rodada | Hora | Bateria (nível) | Bateria (temp. início → fim) | CPU início → fim | Pele no fim | Thermal Status | Uso |
|---|---|---|---|---|---|---|---|
| Aquecimento | 10:00 | 99 → 98% | 27,8 → 29,2 °C | 29,7 → 37,2 °C | 30,8 °C | 0 | conferência (refaz o cache de shaders) |
| R1 | 10:11 | 95 → 94% | 30,7 → 31,8 °C | 38,5 → 40,2 °C | 33,0 °C | 0 | **tabela** |
| R2 | 10:17 | 93 → 92% | 32,1 → 32,9 °C | 39,6 → 41,8 °C | 34,1 °C | 0 | **tabela** |
| R3 | 10:23 | 91 → 89% | 33,2 → 33,9 °C | 38,3 → 43,4 °C | 34,8 °C | 0 | conferência (anomalia, ver abaixo) |
| R4 | 10:27 | 89 → 88% | 34,0 → 34,5 °C | 40,9 → 48,4 °C | 36,1 °C | 0 | conferência (só 1 min de resfriamento) |
| R5 | 10:40 | 86 → 85% | 32,9 → 33,6 °C | 37,6 → 41,1 °C | 34,2 °C | 0 | **tabela** |

- A tabela usa a mediana das **rodadas 1, 2 e 5**. São as rodadas completas (7 voos, meminfo e SurfaceFlinger em todos os estados) e dentro do protocolo: pelo menos 3 min de resfriamento e bateria abaixo de 33 °C.
- O FPS mínimo e o frame pico (pior) são o pior valor entre as 3 rodadas.
- Antes da R5, o app ficou fora de foco por 3 min e a coleta esperou a bateria cair abaixo de 33 °C (34,3 → 32,9 °C em 6 min).
- **Rodada 3, anomalia:** a Zona se encheu com 6 ou mais cartas entre o tabuleiro parado e a Zona com 3, sem nenhuma seleção da sonda.
  - A TEXTURE_MEM pulou de 193 para 210 MB, e a sonda só fez 1 voo.
  - A causa provável é um toque na tela; o jogo não tem retomada de nível salva.
  - Na R4, um registro de `getevent` mostrou 0 toques e os 7 voos correram normais.
  - A R3 fica como conferência dos estados parados e não entra no voo nem na mediana.
- **Rodada 4:** completa, mas começou só 1 min depois da R3 e com a bateria a 34,0 °C. Fica como conferência; os números batem com os das outras rodadas.

## Antes x depois (mediana)

| Estado | FPS médio | FPS mín. (pior) | 1% low | Frame ms p95 | Frame pico (pior) | Frame pico (mediana) | TIME_PROCESS ms | PSS MB | Graphics MB |
|---|---|---|---|---|---|---|---|---|---|
| Tabuleiro parado | 59,7 → 59,7 | 28,1 → 27,9 | 34,4 → 34,5 | 22,3 → 22,2 | 35,6 → 35,8 | 33,2 → 35,0 | 23,8 → 24,1 | 427 → 415 | 191 → 183 |
| Zona com 3 cartas | 59,8 → 59,7 | 30,3 → 16,7 | 37,8 → 37,2 | 22,5 → 22,2 | 33,0 → 60,0 | 29,2 → 34,4 | 23,0 → 23,5 | 403 → 396 | 188 → 181 |
| **Zona com 6 cartas** | 58,2 → **59,7** | 6,2 → **26,5** | 19,6 → **36,4** | 23,0 → 22,4 | 161,7 → **37,8** | 157,4 → **35,9** | 36,5 → 22,9 | 407 → 399 | 192 → 185 |
| Seleção e voo (7 voos) | 59,3 → 59,7 | 11,7 → 14,8 | 22,6 → 27,2 | 22,1 → 22,5 | 85,8 → 67,6 | 72,8 → 64,8 | 33,5 → 33,2 | – | – |
| Memória: mesa parada | 60,0 → 60,0 | 31,0 → 29,7 | 41,4 → 43,1 | 19,9 → 19,8 | 32,2 → 33,6 | 30,5 → 24,4 | 19,8 → 19,6 | 410 → 408 | 184 → 190 |
| Memória: 3 pares | 59,9 → 60,0 | 4,5 → 40,2 | 40,2 → 43,7 | 20,0 → 20,1 | 223,8 → 24,9 | 28,4 → 24,1 | 20,0 → 19,5 | 412 → 409 | 182 → 189 |
| **Memória: virada de par (3x)** | 47,8 → **52,7** | 5,8 → **8,7** | 6,0 → **9,4** | 26,8 → 27,4 | 173,2 → **115,0** | 168,2 → **115,0** | 156,8 → **76,3** | – | – |

- O "antes" da Memória com 3 pares tinha mínimo de 4,5 fps e pico de 223,8 ms por causa do outlier da rodada 4 da primeira medição. A mediana dele já era 28,4 ms.
- Os estados de voo e de virada são janelas curtas logo depois de cada ação, sem pausa para meminfo.
- **Memória e views:**
  - EGL mtrack: 84 MB. GL mtrack: 0,6 MB. TEXTURE_MEM: 183 a 203 MB nos estados parados e 213 MB na virada.
  - Views em `UPDATE_ALWAYS`: 0 em todos os estados de Níveis, como antes; nos 3 pares, de 2 para 0; na virada, o máximo caiu de 3 para 2.
  - O pool ficou fixo em 4 views.
- **SurfaceFlinger:** de 59 a 60 fps apresentados nos estados parados.

### Por rodada, depois (fps médio / mín. / 1% low / pico ms)

| Estado | R1 | R2 | R5 | Aquec. | R3 | R4 |
|---|---|---|---|---|---|---|
| Tabuleiro parado | 59,4 / 27,9 / 32,7 / 35,8 | 59,7 / 28,9 / 34,7 / 34,6 | 59,8 / 28,6 / 34,5 / 35,0 | 59,6 / 33,8 / 36,7 / 29,6 | 59,6 / 26,1 / 32,1 / 38,3 | 59,8 / 31,3 / 37,1 / 32,0 |
| Zona com 3 | 59,7 / 35,3 / 39,2 / 28,3 | 59,9 / 29,1 / 37,2 / 34,4 | 59,6 / 16,7 / 29,1 / 60,0 | 59,9 / 39,3 / 40,3 / 25,4 | (Zona cheia) | 59,9 / 34,3 / 38,6 / 29,2 |
| Zona com 6 | 59,7 / 26,5 / 36,4 / 37,8 | 59,3 / 27,9 / 33,1 / 35,9 | 59,9 / 30,7 / 36,7 / 32,6 | 59,6 / 30,8 / 34,7 / 32,5 | 59,9 / 31,6 / 38,6 / 31,6 | 59,8 / 34,7 / 38,2 / 28,8 |
| Seleção e voo | 59,9 / 14,8 / 27,5 / 67,6 | 59,5 / 15,7 / 27,2 / 63,5 | 59,7 / 15,4 / 26,8 / 64,8 | 59,3 / 17,5 / 26,8 / 57,0 | (1 voo) | 59,8 / 12,1 / 25,2 / 82,9 |
| Memória mesa | 60,0 / 43,3 / 45,3 / 23,1 | 59,9 / 29,7 / 33,4 / 33,6 | 60,0 / 40,9 / 43,1 / 24,4 | 60,0 / 45,6 / 47,0 / 21,9 | 60,0 / 36,0 / 41,1 / 27,8 | 60,0 / 37,5 / 43,5 / 26,6 |
| Memória 3 pares | 60,0 / 41,9 / 43,7 / 23,9 | 60,0 / 41,4 / 44,3 / 24,1 | 60,0 / 40,2 / 42,1 / 24,9 | 60,0 / 35,2 / 41,8 / 28,4 | 59,9 / 34,9 / 38,1 / 28,7 | 59,9 / 24,2 / 33,5 / 41,3 |
| Memória virada | 52,7 / 8,8 / 9,5 / 113,5 | 53,0 / 8,7 / 9,4 / 115,0 | 52,5 / 8,7 / 9,3 / 115,0 | 53,8 / 7,9 / 9,3 / 127,0 | 52,9 / 8,6 / 9,7 / 116,5 | 53,2 / 8,1 / 9,5 / 122,8 |

## Piores frames

### Voos: pior frame por seleção (ms)

| Seleção | Antes (R2 / R3 / R4 da 1ª rodada) | Depois (R1 / R2 / R5) |
|---|---|---|
| 1ª wolf | 23,9 / 36,9 / 24,8 | 22,8 / 26,3 / 26,6 |
| 2ª boar | 21,7 / 36,8 / 23,8 | 24,2 / 22,6 / 23,3 |
| 3ª heart | 33,1 / 22,7 / 28,7 | 21,3 / 29,3 / 24,1 |
| 4ª cat | 23,2 / 24,1 / 23,1 | 26,8 / 26,9 / 26,6 |
| 5ª owl | 28,7 / 21,2 / 28,1 | 26,0 / 21,9 / 31,3 |
| **6ª whale** | 85,8 / 72,8 / 67,6 | **67,6 / 63,5 / 64,8** |
| 7ª gem | 24,2 / 30,4 / 27,1 | 23,5 / 27,2 / 24,3 |

O README da primeira rodada chamou a whale de 5ª seleção. Na ordem do log da sonda, ela é a 6ª.

## Leitura

1. **Zona com 6 cartas: resolvido.**
   - O frame de 157 a 165 ms, que aparecia em todas as rodadas, sumiu. O pico agora é de 32 a 38 ms, igual ao dos outros estados parados.
   - O 1% low subiu de 19,6 para 36,4 fps, e o TIME_PROCESS caiu de 36,5 para 22,9 ms.
   - Os avisos `No Bone2D children` / `Using transform rotation for bone angle` (28 linhas) agora saem num único lote, ao montar o nível, cerca de 11 s antes do tabuleiro (`mascot.gd:156` → `_sync_rig`, no prewarm do loading).
   - Nenhum aviso sai durante a Zona, nas 6 rodadas.
2. **Virada de par na Memória: melhorou, mas não fechou.**
   - O pico caiu de cerca de 170 ms para 113 a 127 ms por virada; na mediana, de 168 para 115 ms.
   - A média da janela subiu de 47,8 para 52,7 fps, e o TIME_PROCESS médio caiu pela metade (157 → 76 ms).
   - O 1% low de 9,4 fps, com 3 viradas em cerca de 240 frames, indica que cada virada ainda tem um frame em torno de 105 a 115 ms.
   - Ainda há até 2 views em `UPDATE_ALWAYS` durante a virada; antes eram 3.
   - Continua sendo o engasgo mais visível no Note9; no PC, o mínimo da virada era de 30 fps.
3. **Voo da whale: melhora pequena.**
   - O pico foi de 68 a 86 ms para 64 a 68 ms (R4, fora do protocolo, deu 83 ms).
   - As outras 6 cartas seguem entre 21 e 33 ms.
   - Como só a whale tem esse pico, o custo parece específico dessa carta: arte maior ou primeira vez da textura no voo. Não é o voo em si.
4. **Sem regressão nos estados parados.**
   - Tabuleiro, Zona com 3 e Memória (mesa e 3 pares) têm média, p95 e 1% low iguais aos de antes, dentro do ruído.
   - O pico de 60 ms na Zona com 3 da R5 é um frame isolado, sem nada no logcat, e não se repete nas outras 5 rodadas.
   - PSS e Graphics ficam na mesma faixa (396 a 415 MB e 181 a 190 MB).
5. **Térmica.** O Thermal Status ficou em 0 em todas as rodadas, sem throttling. A CPU chegou a 48 °C só na R4, a que teve pouco resfriamento.

## Capturas (screencap da R1, overlay escondido, 2960x1440)

- Tabuleiro: [board_landscape.png](board_landscape.png)
- Zona com 6 cartas: [zone6_landscape.png](zone6_landscape.png)
- Memória: [memory_landscape.png](memory_landscape.png)

## Estado final do aparelho

- O preset Android normal foi reexportado às 10:14, com o mesmo código do APK perf e sem a feature `perf_probe`.
  - Arquivo: `build/android/ClawAndCrown.apk`, 258 MB.
  - Assinatura debug 265de023...cb421c, conferida com apksigner.
- Reinstalado com `install -r` às 10:44:17; firstInstallTime continua **2026-12-07 10:56:48**.
- O `perf_probe.log` foi apagado do aparelho. Em `files/` ficaram só `save.json`, `save.json.bak` e `shader_cache`.
- O app abriu no menu em retrato, com Continue, sem overlay e com 0 linhas PERF no logcat.

## Dados brutos

`raw/run0_warmup`, `raw/run1` … `raw/run5`. Cada pasta tem:

- `perf_probe.log` (sonda) e `logcat.txt` (tag godot);
- `meminfo_<estado>.txt`, `sf_<estado>.txt` (SurfaceFlinger) e `battery_<estado>.txt`;
- `thermal_start.txt` e `thermal_end.txt`.

A `raw/run4` também tem o `getevent.txt` (sem nenhum toque na tela).
