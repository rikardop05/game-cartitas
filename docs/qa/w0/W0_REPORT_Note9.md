# Onda 0 — Note9 + mapa 360x800 (Lupa, QA) — 08/12/2026

Build: APK `build/android/ClawAndCrown.apk` exportado 00:14:42 de `eb3878b`, instalado 00:15:10 (`lastUpdateTime`, inalterado no fim da sessão). Entre `eb3878b` e `14142b0` só mudou `docs/` → equivalente ao commit atual (confirmado pela Forja).
Aparelho: SM-N9600, 1440x2960 (18.5:9), density override 560, retrato.

## W0.1 — Derrota/vitória (toque + voltar do Android)

**Soft-lock: NÃO reproduziu.** O botão voltar fecha o app (é o W1.2, não um soft-lock).

| Caso | Resultado | Evidência |
|---|---|---|
| Derrota (Level 1, 8ª carta com a zona 7/7 sem trinca) | Tela DERROTA aparece; relógio para (01:08) | `note9_12_zone6`, `note9_13_after7`, `note9_14_defeat` |
| Derrota → toque "Tentar de novo" | **OK**: tabuleiro novo, relógio volta a 00:03 | `note9_15_after_retry_tap` |
| Derrota → toque "Sair" | **Responde**, mas vai para o **MENU PRINCIPAL**, não para o mapa (o critério do W1.4 e o relatório §5.2 esperam o mapa) | `note9_18_defeat2`, `note9_19_after_sair_tap` |
| Derrota (Level 6) → **voltar do Android** | **App fecha**: `Process com.cartitas.clawandcrown has died: fore TOP` + `Force removing ... app died, no saved state` | `note9_21_defeat3`, `note9_22_after_back_on_defeat`, `note9_logcat_back_on_defeat.txt` |
| Vitória (Level 1, 1★, 02:54) | Tela VITÓRIA com Continuar / De novo / Sair | `note9_39_victory` |
| Vitória → toque "De novo" | **OK**: Level reinicia, 00:03 | `note9_40_after_denovo_tap` |
| Vitória (2ª, 03:05) → **voltar do Android** | **App fecha** (mesmo log) | `note9_50_victory2`, `note9_51_after_back_on_victory`, `note9_logcat_back_on_victory.txt` |

Não testei por toque no aparelho: "Continuar" e "Sair" da vitória (cada vitória custa uns 5 min de jogo). Ficam com o Ponte no PC, onde o código é o mesmo. Teclado e gamepad também ficam com o Ponte.

**Hipótese do relatório:** os toques chegam e o overlay responde na build atual. O soft-lock de 05/12 não aparece. O voltar do Android encerra o processo em qualquer tela (`quit_on_go_back` padrão do Godot), e isso alimenta W1.2/W1.1.

## W0.3 — Fase 1 cortada no mapa em retrato

**§7.8 (nó 1 cortado na borda esquerda): RESOLVIDO.** O critério estrito "fases 1–3 inteiras na posição inicial" **falha em telas altas**.

Código (`scripts/ui/level_select_map.gd`, `_layout_map`): em retrato o mapa preenche a altura e centraliza no `get_unlocked_level()`, com clamp `[viewport - displayed, 0]`. Com save novo, o clamp segura o mapa na borda esquerda.

| Captura | Nó 1 | Nó 2 | Nó 3 |
|---|---|---|---|
| PC 360x640, save novo (`pc_map_portrait_360x640_fresh`) | inteiro | inteiro | inteiro |
| PC 360x740 (aspecto do Note9), save novo | inteiro | inteiro | **cortado na borda direita (~metade)** |
| PC 360x800 (20:9), save novo | inteiro | inteiro | **fora da tela** (só aparece arrastando) |
| PC 360x800, progresso até 5 (`*_progress5`) | fora (abre centrado no nó 5, o atual) | fora | cortado na borda esquerda |
| Note9 real, save do usuário (desbloqueado 6, pino no 5) | abre centrado no 5 (`note9_02_map_portrait_initial`) | — | cortado à esquerda |
| Note9, arrastado até o limite esquerdo (`note9_04_...left_max`) | **inteiro**, sem corte | inteiro | cortado à direita |

O PC em 360x800 com progresso 5 é idêntico ao aparelho (mesmo enquadramento), então a simulação é fiel.

Desvio (para o dono do layout decidir): em 20:9 a escala por altura deixa cerca de 1/3 do mapa visível e só os nós 1–2 cabem. Para cumprir "1–3 inteiras" seria preciso limitar a escala em retrato ou deslocar o foco. Abrir centrado no nó atual é o comportamento esperado com progresso; o problema aparece só com save novo.

Observação extra (fora do W0.3): em 360x800 com progresso 5, o selo do nó **10** fica escondido sob o cadeado do nó 9/10 (`pc_map_portrait_360x800_progress5`, por volta de x=150–215, y=705). Só o "0" aparece.

## Achados de passagem (para W2.3)
Na build instalada, os balões do mascote em PT usam termos em EN: "Cartas da **Reserve** voltam.", "**Refresh** reembaralha o tabuleiro.", "**Hold** move 3 cartas à **Reserve**.", "**Undo** devolve a última carta.", "Travou? Use os **Support Decks**." (`note9_16_state`, `note9_32`, `note9_47`, `note9_44`, `note9_49`).

## Infra
O daemon do adb caiu 2 vezes durante a sessão. Causa provável, segundo a Forja: os exports headless do Godot consultam o adb. Com o aparelho em uso por um agente, evitar exports em paralelo.

Script de captura (só QA): `docs/qa/w0/capture_map_w03.gd`, rodado com `APPDATA` descartável (não toca o save real).
