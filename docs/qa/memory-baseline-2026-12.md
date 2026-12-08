# Baseline de memória no Note9 — W0.4 (08/12/2026)

- **Aparelho:** Samsung Galaxy Note9 (SM-N9600), Android 10, tela de 1440x2960, adb via Wi-Fi.
- **Build:** APK `build/android/ClawAndCrown.apk`, exportado às 00:14 de 08/12 a partir de `eb3878b`. É equivalente ao `14142b0`, porque entre os dois só mudou `docs/`. Release, arm64-v8a, GL Compatibility, texturas como estão hoje (sem a compressão do W3.1).
- **Método:** `adb shell dumpsys meminfo com.cartitas.clawandcrown`, com 3 amostras por tela, a 4 s uma da outra, e a mediana na tabela (KB / 1024 = MB). **PSS** é o `TOTAL PSS` do processo. **Graphics** é o valor do *App Summary* (`EGL mtrack` + `GL mtrack` + `Gfx dev`). Orientação retrato (a configuração salva), idioma PT, save do aparelho (Levels 1–4 concluídos; o pino do mapa está no Level 5).
- **Fase com ambiente:** Level 5 (cenário de outono com partículas de ambiente), medida ~30 s depois de entrar.
- Os dumps brutos (amostra 2 de cada tela) ficam em `docs/qa/memory-baseline-2026-12/`.

## Referência do relatório (05/12)

354 MB de PSS e 177 MB de gráficos (build de 05/12, tela não especificada).

## Sequência de uso (app frio → menu → mapa → Level 5 → menu → Coleção)

| Tela | PSS total (MB) | Graphics (MB) | EGL mtrack | Gfx dev | Native Heap | Code |
|---|---:|---:|---:|---:|---:|---:|
| Menu (app frio) | 237,7 | 114,3 | 100,3 | 13,4 | 72,5 | 40,3 |
| Mapa | 274,8 | 125,0 | 100,3 | 24,2 | 98,2 | 40,9 |
| Level 5 (ambiente) | 365,5 | 155,1 | 100,3 | 54,2 | 158,3 | 41,4 |
| Menu, ao voltar do Level | 370,1 | 163,2 | 100,3 | 62,3 | 154,8 | 41,4 |
| **Coleção (fim da sequência)** | **393,9** | **175,6** | 100,3 | 74,8 | 166,0 | 41,7 |

## Tela isolada (app frio → direto para a tela)

| Tela | PSS total (MB) | Graphics (MB) | EGL mtrack | Gfx dev | Native Heap | Code |
|---|---:|---:|---:|---:|---:|---:|
| Menu | 237,7 | 114,3 | 100,3 | 13,4 | 72,5 | 40,3 |
| Coleção (menu → Coleção) | 286,5 | 131,8 | 100,3 | 31,0 | 103,4 | 38,4 |
| Level 5 (menu → mapa → Level 5) | 347,7 | 137,8 | 83,6 | 53,6 | 158,8 | 41,2 |

Pico observado: 368,7 MB de PSS e 164,2 MB de Graphics na primeira amostra do Level 5 da sequência, logo depois do loading.

## Leitura

1. **O pior caso de hoje (≈394 MB de PSS e ≈176 MB de gráficos, na Coleção depois de jogar) está no mesmo patamar do relatório (354 / 177).** O que entrou depois de 05/12 (ambiente, packs de Settings, Coleção e Mapa) não reduziu nada.
2. **O `EGL mtrack` fica fixo em ~100 MB desde o menu.** Ele é alocado no início e não varia com a tela (no Level a frio ficou em 84 MB). O que cresce é o `Gfx dev` (13 → 75 MB) e o Native Heap (72 → 166 MB).
3. **A memória não volta ao sair de uma tela.** O menu passa de 238 MB (frio) para 370 MB depois de uma fase: +132 MB de PSS, +49 MB de `Gfx dev` e +82 MB de Native Heap ficam retidos. A Coleção custa 287 MB a frio e 394 MB depois de jogar. Isso sugere texturas que continuam referenciadas ou em cache depois que a cena sai (pré-carregamento do loading, caches estáticos), ou memória que o alocador não devolve ao sistema.
4. **O Native Heap do Level (~158 MB) pesa tanto quanto a parte gráfica.** É onde ficam as imagens decodificadas na CPU e o estado das cenas. Com texturas lossless, sem compressão VRAM (o caso de hoje), cada imagem também passa pela RAM.
5. **Meta proposta para o W3.1:** no pior caso, Graphics **≤ 120 MB** e PSS **≤ 300 MB**, mantendo heróis e expressões lossless (D1). A compressão reduz o `Gfx dev` e parte do Native Heap. A retenção entre telas (item 3) precisa de investigação própria, porque a compressão sozinha não resolve.

## Como repetir

```bash
export MSYS_NO_PATHCONV=1
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe -s 192.168.15.2:5555"
$ADB shell am force-stop com.cartitas.clawandcrown
$ADB shell monkey -p com.cartitas.clawandcrown -c android.intent.category.LAUNCHER 1
# navegue até a tela e espere ~10 s (Level: ~30 s)
$ADB shell dumpsys meminfo com.cartitas.clawandcrown | grep -E "TOTAL PSS|Graphics:|EGL mtrack|Gfx dev|Native Heap:"
```

Pendente: medir em **paisagem**. A orientação salva era retrato, e trocar exige mudar a configuração do jogador no aparelho.
