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

## W3.1 + limpeza de caches juntos (08/12, 17:10–17:30, Note9, retrato)

APK `ClawAndCrown-w31-clean.apk` (196,7 MB): tronco de 08/12 16:56 (com a limpeza de caches, auto-pausa, Inclinação 3 s) + os 161 `.import` comprimidos do W3.1 (heróis, cartas e expressões lossless). Mediana de 3 amostras. Sequência: menu frio → mapa → **Level 9** (o mapa abriu rolado perto do 9; o Level 5 do baseline não estava à vista) → Pausa → Sair → mapa → menu → Coleção.

| Tela | PSS (MB) | Graphics (MB) | Gfx dev | Native Heap |
|---|---:|---:|---:|---:|
| Menu frio | ~299,7 (ver nota 1) | 110,5 | 7,2 | 84,4 |
| Mapa | 319,6 | 117,7 | 14,5 | 115,5 |
| Level 9 | 369,6 | 154,6 | 51,3 | 127,3 |
| Mapa após o Level | 366,8 | 133,4 | 30,2 | 146,7 |
| Menu após o Level | 348,4 | 134,9 | 31,6 | 126,8 |
| **Coleção (pior caso, vinda do menu após o Level)** | **304,8** | **125,6** | 39,4 | 98,5 |

Contra a meta (pior caso = Coleção): **Graphics 125,6 MB (meta ≤ 120: faltam 5,6 MB); PSS 304,8 MB (meta ≤ 300: faltam 4,8 MB)**. Contra o baseline da mesma tela (393,9 PSS / 175,6 Graphics): −89 MB de PSS e −50 MB de Graphics (−28% no Graphics). O pico agora é o Level (154,6 Graphics, 369,6 PSS): as cartas de herói lossless (D1) dominam ali; o baseline do Level 5 tinha 155 MB de Graphics, então o Level em si não melhorou — melhorou o que fica depois dele.

Notas: (1) o PSS do menu frio é a linha `TOTAL` de uma leitura avulsa (299.716 KB), não da mediana do script. (2) O Level 9 tem mais cartas de herói na mesa que o Level 5: não é comparação exata. (3) O `Code` do PSS é ~61 MB (APK maior mapeado em memória). (4) Durante a medição o app foi para segundo plano uma vez (processo vivo, sem crash; o lmkd matou apps do sistema): repeti a Coleção na mesma sessão. (5) A orientação salva estava em Paisagem (a Lupa autorizou trocar): medi em Retrato e devolvi Paisagem no fim.

## Investigação dos ~6 MB restantes na Coleção (08/12, sonda no PC, tronco com W3.1 + limpeza)

`tests/probe_texture_memory.gd`, Coleção no fim da sequência: `texture_mem` 111,6 MB (PC). O que a Coleção mantém em cache (35 imagens): os **14 retratos de herói** (`assets/ui/heroes/hero_*.png`, 12 deles ~1040×1450, 4,4–6,0 MB RGBA cada, lossless por D1), mais o fundo da própria Coleção (`menu_bg_library`, necessário), `card_bg_forest` (necessário) e quadros pequenos. **Nada vindo do menu ou do Level fica retido** (a limpeza de caches funciona): o cache da Coleção é só o que ela mesma carrega.

Achado: **os cartões bloqueados desenham o retrato lossless inteiro e só o escurecem** (`face.modulate = Color(0.04, 0.04, 0.07)` em `make_card_visual`, `collection_screen.gd`). Ou seja, cada herói ainda bloqueado carrega ~5,5 MB de RGBA (+ mipmaps) para mostrar uma silhueta preta. Com o save de teste (8/15 liberadas) são ~6 heróis só de silhueta: **~35–45 MB de memória gráfica** que não aparecem como arte. É de longe a maior folga (os 6 MB da meta são uma fração disso), e não toca na arte dos heróis desbloqueados (D1 intacto).

Proposta (não implementada; `collection_screen.gd` é da Vitral e a decisão é do orquestrador): gerar com um script de `tools/` uma silhueta nova por herói (`assets/ui/collection/silhouettes/<hero>_sil.png`, ~384 px de largura, só alfa; o cartão mostra o herói a ≤ ~320 px no Note9) e usar essa textura nos cartões bloqueados no lugar do retrato escurecido. Não há perda visual porque a silhueta já é preta. Quem usa `make_card_visual` com `locked=true` (Coleção e a revelação) precisa da mesma troca.

Sem esse corte, o fundo do menu não é problema: cada fundo de menu comprimido pesa ~1,5–3 MB no aparelho e só um fica carregado por vez.

## Silhuetas dos cartões bloqueados (O-34, 08/12): PC medido, Note9 PENDENTE

- **PC** (`tests/probe_texture_memory.gd`, conteúdo idêntico ao APK): `texture_mem` da Coleção no fim da sequência **111,6 → 58,0 MB (−53,6 MB)**; os 8 retratos de heróis bloqueados saíram do cache e entraram 10 silhuetas de 0,5–1,0 MB. Visual: `docs/visual-reference/silhouettes/` (antes/depois, PT/EN, 360×640 e 640×360, diferença média 0,24/255, máx. 32, só borda; Lupa aprovou).
- **Note9: medição NÃO conclusiva, repetir.** APK `ClawAndCrown-w31-sil.apk` (com silhuetas) mediu Coleção 144,8 MB Graphics / 362 MB PSS, e o Level 9 com Native Heap 179 MB (antes 127). Na mesma sessão, o APK anterior `diag2` (sem silhuetas) mediu Coleção 125,8 / 341,8 e Native Heap do Level 127. O `EGL mtrack` varia entre aberturas do app (84–100 MB) e o tronco mudou entre os dois APKs (trabalho de outros agentes), então o ganho no aparelho não está provado nem refutado: refazer o A/B com o mesmo tronco (APK com e sem as silhuetas exportados do mesmo estado) e 2 aberturas cada. Antes de concluir, conferir também por que o Native Heap do Level subiu no APK novo (não é da silhueta: o Level não a usa).

## Subida de ~52 MB no Native Heap do Level (investigação no PC, 08/12) — sem culpado no código

Sintoma (Note9): Level 9 com Native Heap 179 MB (e 199 MB no mapa depois de sair) no APK `sil`, contra 127/122 MB no `diag2` medido na mesma sessão.

- **Diferença de conteúdo entre os dois APKs** (CRC de todos os arquivos do zip): só as 14 silhuetas (+ `.import`/cache) e 4 scripts: `collection_screen`, `hero_card_art`, `level_screen` (`.gdc` +141 bytes) e `level_select_map`. Nenhum asset, áudio, fase ou preset mudou. Tutorial, HowToPlay, MascotHints, fallback do tabuleiro e a pausa já estavam nos dois APKs.
- **PC, memória estática do engine (`tests/probe_level_static.gd`, menu → Level 9 → menu):** tronco atual 58,4 → 74,0–76,4 → 69,2 MB; `373ec49` (sem nenhum trabalho de W1–W4) 57,7 → 75,0 → 67,5 MB. Ou seja, **todo o trabalho novo (tutorial, hints, HowToPlay, fallback, pausa, silhuetas) soma ±2 MB de memória estática no Level**, nada perto de 52 MB. (O 373ec49 ainda retém 119 MB de textura no menu por não ter a limpeza de caches; o tronco volta a 31 MB.)
- **Gerador de tabuleiro/fallback W3.6** (`tests/probe_level_gen.gd`, Level 9, 20 cargas com sementes aleatórias): 58–550 ms, +0,2 MB, nenhuma usou o fallback. Não é o gerador.
- **Conclusão:** não é código. O `EGL mtrack` já varia 84–100 MB entre aberturas, o Graphics do Level 9 também variou entre sessões do mesmo APK (155 → 137 MB) e o aparelho estava sob pressão de memória (o lmkd matou apps do sistema durante a sessão). Hipótese mais provável: variância do alocador/driver do Note9 entre sessões (o Native Heap guarda cópias do driver e não devolve ao sistema). **Para fechar: repetir no aparelho 2 aberturas por APK (com e sem silhuetas, mesmo tronco) e comparar a mediana, sem trocar a orientação entre as medições.**

## A/B das silhuetas no Note9 (09/12, HEAD 02bad10, retrato, 2 aberturas por APK)

APKs idênticos exceto `collection_screen.gdc` (com e sem a troca por silhuetas). Sequência: menu frio → Continuar (Level 9) → Pausa/Sair → mapa → menu → Coleção (topo). 3 amostras por tela; valores da última amostra, em MB. IP do aparelho mudou para 192.168.15.11:5555.

| Tela (métrica) | COM sil r1 | COM sil r2 | SEM sil r1 | SEM sil r2 |
|---|---:|---:|---:|---:|
| EGL mtrack (sessão) | 102,7 | 102,7 | 85,6 | 102,7 |
| Level 9: Graphics / Gfx dev | 160,9 / 57,6 | 163,8 / 60,5 | 167,8 / 81,7 | 164,6 / 61,3 |
| Level 9: Native Heap | 175,2 | 120,2 | 179,3 | 176,1 |
| Level 9: PSS | 422,8 | 370,0 | 433,1 | 426,6 |
| Coleção: Graphics / Gfx dev | 145,3 / 42,1 | 145,3 / 42,0 | 126,3 / 40,2 | 143,6 / 40,3 |
| Coleção: PSS | 383,6 | 361,3 | 399,0 | 362,4 |

- **Silhuetas: nenhum ganho mensurável no aparelho** (Gfx dev da Coleção 42,0 vs 40,3; o Graphics varia com o EGL mtrack da sessão, 85,6 ou 102,7). O ganho de ~54 MB do PC não apareceu no `dumpsys`. Visualmente são idênticas (aprovado pela Lupa), então a troca é inofensiva, mas o benefício de memória NÃO está confirmado no Note9.
- **Native Heap do Level:** o mesmo APK deu 175,2 e 120,2 MB em duas aberturas (COM sil) e 176–179 (SEM sil). A "subida de 52 MB" é variância entre aberturas, não vem de código nem das silhuetas: o intervalo 120–179 aparece nos dois APKs.
- Todos os números do Level 9 ficam bem acima da medição de 08/12 (PSS 369,6, Graphics 154,6): o tronco atual (Onda 4: tutorial, dicas, combos) pesa mais no Level; ver a tabela acima antes de dar a meta O-26 como cumprida.

## O-38: assets novos da Onda 4 em VRAM/size_limit (09/12, Note9, retrato, 2 aberturas)

Mudança só em `.import` (D1 intacta): `speech_bubble` (2172x724) e `speech_bubble_tail` (1248x873) → VRAM (mode=2, mipmaps; o código usa coordenadas em px da fonte, então NÃO usei size_limit nelas); `combo_plate` size_limit 512 (exibida a 110–120 px de largura), `medal` e `pointer_paw` size_limit 256 (exibidas a 15–64 px), `icon_pause` size_limit 256; mipmaps ligados nos 3 que não tinham. Estimativa de textura residente: −10,8 MB (15,4 → ~4,6).

| Métrica (última amostra) | Antes (COM sil r1 / r2) | Depois (O38 r1 / r2) |
|---|---:|---:|
| Level 9: Gfx dev | 57,6 / 60,5 | 49,5 / 50,2 |
| Level 9: Graphics (EGL 102,7 / 85,6) | 160,9 / 163,8 | 152,8 / 136,4 |
| Coleção: Gfx dev | 42,1 / 42,0 | 42,1 / 41,9 |
| Menu frio: Gfx dev | 8,2–8,5 | 8,2–8,4 |

- **Level 9: −8 a −10 MB de Gfx dev** (métrica estável). A Coleção não usa esses assets e não mudou; o ganho está todo no Level.
- Em sessões com EGL 85,6 o Graphics do Level 9 fica em 136 e o da Coleção em 128 (≈ a meta O-26 de 120–125); com EGL 102,7, 153 e 145. O Native Heap continua bimodal (≈119 ou ≈177 MB entre aberturas do mesmo APK).
- As vinhetas do HowToPlay e o resto da Onda 4 só usam assets já comprimidos (barra, moldura, combo_burst) ou o `pointer_paw`, já tratado.
- Capturas antes/depois (balão, rabicho, dicas da mascote, painel de resultado/medalha, placa COMBO, HowToPlay): `docs/visual-reference/w4_assets_vram/`; o balão e o rabicho saem mais suaves (mipmaps). Scripts: `tests/capture_combo_plate.gd` (novo).

## Troca das artes por versões 2x (09/12): size_limit por grupo

Os PNGs-fonte de personagens (alfa preservado) e de fundos passaram a 2x; o runtime é limitado pelo que a tela precisa (Note9 e janela 1440p = 4 px por unidade de design, nas duas orientações). Medido no E:/Cartitas por script temporário (layout, sem alterar o projeto).

| Grupo | Fonte 2x | `size_limit` | Maior exibido (px) | RAM/textura antes → depois |
|---|---|---|---|---|
| Cartas de tabuleiro (14) | 1914² | 384 | 260–308 | 4,7 → 0,75 MB |
| Heróis base (18) | ~2060×2900 | 1024 | 920 (mascote), ~850 (detalhe da Coleção) | 7,6 → 3,8 MB |
| Expressões (56) | até ~1650 de altura | 1024 | 920 (mascote), 1240 (revelação paisagem) | 2,0 → 3,1 MB (+) |
| Fundos de Level, paisagem (9) | 3344×1882 | 2560 | 2960 (Note9), 2560 (PC) | VRAM 0,75 → 1,8 MB |
| Fundos de Level, retrato (9) | 1058×1882 | sem limite | 1440×2960 | VRAM 0,24 → 0,95 MB |
| menu_backgrounds (6) / loading_bg (2) | 3344×1882 | 2560 | ~3072 | VRAM 0,75 → 1,8 MB |
| card_bg da Coleção (3) | 2048×3072 | 1280 | 800×1200 | 1,5 → 1,0 MB |

- Tamanho dos `.ctex` (soma por grupo, MB): cartas 4,4 → 1,1; heróis base 12,7 → 7,7; expressões 29,7 → 61,0; fundos de Level 17,9 → 48,8; menu_bg 8,4 → 21,1; card_bg 6,0 → 4,2; loading_bg 3,0 → 7,1. Em modo `mode=1` (WebP com perda, q 0,85) e `mode=0` (sem perda) o `.ctex` guarda a imagem já redimensionada.
- **APK debug** (assinatura de debug, mesmo build do HEAD edf90c6 + 2x): 206,2 MB (0c9c778) → **254,4 MB (+48,2 MB, +23 %)**. **Release**: 200,8 MB (baseline de 09/12) → **252,5 MB (+51,7 MB)**; este valor é de um export release SEM assinatura (as credenciais de release não estão no ambiente da Forja), só para medir tamanho.
- **Memória de texturas no PC** (`RENDERING_INFO_TEXTURE_MEM_USED`, retrato, HEAD antigo → 2x com limites): Level 9 **97,1 → 58,1 MB**; Level 5 89,4 → 54,4; menu 22,3 → 19,8; Coleção 31,0 → 32,3.
- **Note9** (retrato, 2 aberturas, APK antigo 0c9c778 × APK 2x, mesma sessão; Gfx dev em MB): menu 7,3 → 8,2; Level (Continue) 58,5 → 61,6; Coleção 31,5 → 32,1. Variação entre aberturas do mesmo APK de até ±4 MB no Level, então a diferença no Level não é significativa e **o ganho de −39 MB medido no PC não apareceu no Gfx dev do aparelho**; a investigação (GL mtrack, outro Level) ficou pendente porque o aparelho foi retomado pelo usuário.
- Código: `HeroRoster.EXPRESSION_BOUNDS` (Rect2i em pixels) virou frações do alfa em `data/expression_bounds.json` (gerado por `tools/measure_expression_bounds.gd`; medido == antigo em 56/56 nos PNGs 1x). `hero_card_ink.json` e as silhuetas da Coleção NÃO foram regerados (decisão do usuário; mesma proporção).
- Capturas antes/depois (expressões, Coleção, tabuleiro, menu, loading, tutorial): `docs/visual-reference/w2x_upscale/compare_*.png` (esquerda = antes, direita = depois).

## Como repetir

```bash
export MSYS_NO_PATHCONV=1
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe -s 192.168.15.11:5555"
$ADB shell am force-stop com.cartitas.clawandcrown
$ADB shell monkey -p com.cartitas.clawandcrown -c android.intent.category.LAUNCHER 1
# navegue até a tela e espere ~10 s (Level: ~30 s)
$ADB shell dumpsys meminfo com.cartitas.clawandcrown | grep -E "TOTAL PSS|Graphics:|EGL mtrack|Gfx dev|Native Heap:"
```

Pendente: medir em **paisagem**. A orientação salva era retrato, e trocar exige mudar a configuração do jogador no aparelho.
