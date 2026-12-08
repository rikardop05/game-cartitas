# Revisao Lupa — fatia do Ponte (W2.5, W2.8, W4.6, W3.7) — 08/12
Capturas: docs/visual-reference/w2_5_safe_area/ (before_/after_; 640x360 notch esquerdo, 740x360 direito, 360x640 e 360x800 topo; PT conferido em todos, EN so por amostra). Escala 2x (dividir por 2 = dp).

## W2.5 Safe area — APROVADO
- Menu, mapa, colecao, nivel e pausa: nenhum elemento interativo sob o recorte nos 4 tamanhos. Before: no menu 740x360 o "?" (x~705 de 740) ficava sob o recorte (x>688) e em 360x640 o titulo "Selecionar nivel" e os icones do menu encostavam no recorte; after: cabecalho/icones descem abaixo do recorte (portrait) ou deslocam 30 dp (paisagem esquerda) e o mapa ocupa a area segura (faixa escura nas laterais).
- Nit: no mapa 640x360 o mapa encolhe ~6% para caber (borda escura de 30 dp a esquerda); aceitavel.
- Obs.: as capturas de nivel mostram a dica W2.7 em versao antiga ("3★ por mais 44 s ▮27 ▯7", icones ilegiveis que ja recusei). Confirmar que o tronco integrado usa o after2 do Vitral (texto "Restam N · M livres").

## W3.7 Sair no mobile — APROVADO
- after_menu_mobile_*: 3 botoes (Continuar/Iniciar Opcoes), sem Sair; botoes recentralizados no painel (nos 4 tamanhos); PC mantem 4 botoes (after_menu_*).

## W2.8 Cadeados — DESVIOS
1. Dica "Nivel 9 · Complete os niveis 5–8 para liberar" (after_map_lockhint_640x360_left_pt.png, y~985 da folha, ~y 330 dp): o texto cobre a placa "∞ Infinito" (as duas legendas se sobrepoem, "Infinito" aparece por baixo do texto). Esperado: dica acima/abaixo da placa, sem colisao (>=6 dp). Idem 740x360 (conferir).
2. Dica do Infinito em retrato (after_map_endlesshint_360x640_top_pt.png): "Infinito: complete o nivel 15 para liberar" tem o fim ("to") cortado/sobreposto pela propria placa Infinito (texto ~y 735 px, placa na mesma linha, x 1790-1925 da folha). Esperado: texto inteiro sem cobrir a placa.
3. Em paisagem a dica do Infinito fica ~10 dp da placa (OK), mas a de nivel encosta a 8 dp do no "4" (x 405 vs texto 437 na folha): afastar >= 6 dp.
Arquivo: scripts/ui/level_select_map.gd (posicao do rotulo de dica vs placa Infinito).

## W4.6 Recorde no mapa — DESVIOS
1. Medalha perdida: em TODAS as capturas after_map* aparece uma medalha laranja ~11–15 dp em ~(47,66) dp de 640x360, logo abaixo do cabecalho, no canto do mapa (posicao 0,0 do viewport), mesmo sem o toque no nivel. Deve ficar so ao lado das estrelas do nivel que a ganhou (nivel 2). Provavel: medalha de outro nivel sem posicao definida (`LevelMedal%02d`, `_medal_art`) ou nao escondida.
2. Texto "Nivel 2 · 3 ★ · recorde 00:42 · medalha": legivel (placa translucida), mas "medalha" sem verbo/valor soa incompleto (esperado: "medalha de bonus" ou icone). Em retrato (after_map_record_360x640_top_pt.png) a linha cobre as estrelas dos nos 3 e 4 e a placa Infinito (y ~750 px na folha). Esperado: legenda sem cobrir estrelas nem a placa.
3. Nit: medalha ao lado das estrelas ~11 dp, pouco legivel; ok se a legenda a explica.

---
## Reenvio (w2_8_w4_6_fix/): DESVIOS restantes (3), 2 itens resolvidos
Resolvido: medalha perdida no canto do mapa (some; medalha agora ao lado das estrelas do nivel 2); texto "medalha de bonus"; legenda de recorde e do Infinito em retrato quebra linha e nao cobre estrelas nem placa (folga ~8–12 dp); legenda do Infinito em paisagem a ~10 dp da placa; 740x360 PT e EN 640x360 do recorde completos.
Restam:
1. **Lockhint em retrato cobre a placa Infinito** (after_map_lockhint_360x640_top_pt/en e 360x800): a 2a linha ("niveis 5–8 para liberar"/"5–8 to unlock", y~748 da folha, ~y 598 dp em 360x640) fica sobre a placa "∞ Infinito/Endless" (placa y~740–790): letras sobrepostas, a placa aparece por baixo. Esperado: folga >=6 dp (a legenda do Infinito e a de recorde ja fazem isso).
2. **Lockhint em paisagem cobre o proprio cadeado/vizinhos** (640x360 PT: a caixa "Nivel 9 · Complete os niveis 5–8 para liberar" cobre ~1/3 do cadeado do nivel 9; 740x360 tambem cobre um cadeado vizinho). Ponte ja listou como ressalva; para mim e desvio: o toque no cadeado esconde o proprio alvo. Esperado: legenda acima/abaixo do no sem cobri-lo (ou no rodape como a do Infinito).
3. **Recorde 640x360 PT truncado**: after_map_record_640x360_left_pt.png mostra "Nivel 2 · 3 ★ · recorde 00:42 · medalha de" (faltam "bonus"); a caixa/placa acaba no x ~600 da folha (~300 dp) e o texto e cortado. 740x360 PT e EN 640x360 saem completos, entao a largura maxima da legenda em 640 PT e a causa (provavel: largura util menor que o texto sem quebra de linha como no retrato). Esperado: quebrar em 2 linhas ou limitar a legenda e reduzir a fonte, sem cortar.
Nit: "Nivel 4 · 3 ★" solto no rodape de lockhint/endlesshint retrato = tooltip nativo (artefato do mouse, concordo com o Ponte; nao e desvio).

---
## Reenvio 2 (O-33, w2_8_w4_6_fix/): quase APROVADO — 1 desvio + 1 nit
Resolvido (medido nas capturas): lockhint em retrato (360x640 PT, 360x800 EN) agora e uma faixa na borda inferior, ~6–8 dp da placa Infinito, sem tocar a placa (OK); lockhint em paisagem 640x360/740x360 nao cobre mais cadeado nem vizinhos (OK); recorde 640x360 PT completo em 2 linhas ("Nivel 2 · 3 ★ · recorde / 00:42 · medalha de bonus"), sem corte (OK); 740x360 PT em 2 linhas OK; Infinito em paisagem/retrato OK; tooltip nativo ausente.
Resta:
1. **Recorde em 360x640 cobre o no/estrelas** (after_map_record_360x640_top_pt.png): a faixa fica estreita (~110 dp) e com 4 linhas ("Nivel 2 · 3 ★ · / recorde 00:42 / · medalha de / bonus"); o canto superior esquerdo da faixa cobre o numero do no 3 (circulo ~50% coberto, x~150–215 da folha) e encosta nas estrelas do no 4. EN 360x640 (3 linhas) corta as estrelas do no 4 na borda da faixa. Esperado: a faixa nao sobrepoe no nem estrelas (como no 360x800, onde a faixa e larga e fica de fora). Sugestao: em retrato estreito usar a largura toda da borda inferior acima/abaixo da placa Infinito, ou subir a placa Infinito, ou 2 linhas com fonte menor.
Nit: em lockhint aparece o rotulo "Nivel 5 · 0 ★"/"Level 5 · 0 ★" (no 5 com foco) acima da faixa; em 640x360 PT (after_map_lockhint_640x360_left_pt.png) o rotulo encosta/entra na borda superior da faixa (~0 dp de folga) — se for para ficar, dar >=6 dp; em 360x800 EN fica sobre a placa Endless sem tocar. Confirmar que e o foco padrao e nao o mouse.

---
## Reenvio 3 (17:56): APROVADO (W2.5, W2.8, W3.7, W4.6)
- Recorde em 360x640 PT e EN: agora faixa de largura total na borda SUPERIOR do mapa, 1–2 linhas ("Nivel 2 · 3 ★ · recorde 00:42 · medalha de bonus" / "Level 2 · 3 ★ · best 00:42 · bonus medal"), sem tocar no 3, nas estrelas do 4, na placa Infinito nem em cadeados; 360x800 inalterado e OK.
- Lockhint 640x360 EN, 740x360 PT, 360x800 EN, 360x640 PT: faixa limpa, sem rotulo extra.
- Unica sobra (nao bloqueia): after_map_lockhint_640x360_left_pt.png ainda mostra o rotulo "Nivel 5 · 0 ★" encostado no topo da faixa (nas outras 4 capturas conferidas nao aparece). Parece o mesmo artefato de mouse; recapturar esse arquivo para o registro ficar limpo.
