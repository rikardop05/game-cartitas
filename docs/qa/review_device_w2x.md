# Revisão no aparelho — artes 2x (APK debug 2x, sem o ícone do troféu) — Note9, 09–10/12/2026

Note9 (SM-N9600), 1440x2960 em RETRATO (o aparelho ficou em retrato; paisagem não testada, ver pendências), idioma do aparelho/jogo EN, save REAL do usuário (só naveguei: nada foi concluído; estrelas 27/45 iguais antes e depois). adb pelo serial 26c2b6d03a217ece.
Capturas: `docs/qa/device_w2x/` (m00 menu, m01–m03 Coleção, m04 mapa, m05–m08 Level 9, m09–m14 pausa, q1–q5 saída).

## Veredito: arte 2x APROVADA no aparelho (nitidez, enquadramento, sem mosaico/halo); 2 desvios fora da arte 2x

### Aprovado
- **Menu (retrato)**: fundo, logo, plaquetas e ícones (troféu/Coleção, config, ajuda) nítidos, sem blocos nem cintilação (m00, q5).
- **Coleção, grade (retrato)**: 9 heróis com moldura dourada + 6 silhuetas bloqueadas; arte e molduras nítidas, sem mosaico (m01).
- **Coleção, detalhe (Mira)**: arte da carta, título e painel de texto nítidos; texto dentro do painel em 2 linhas; botão fechar ok (m02).
- **Level 9 (retrato), cartas 384**: em recorte 1:1 (m05_crop_cards.png) molduras, rostos e brilhos limpos, sem escada nem halo; cartas escuras (cobertas) mantêm contraste; os decks (11/10) idem.
- **Mascote/expressões**: pose gritando (m05_crop_mascot.png) e "?" com 2 cartas na Zona (m07/m08) nítidas, mesmo ponto de ancoragem (pés/mão/espada), sem corte. Zona, poderes (Hold x2 / Undo x6 / Refresh x3), cabeçalho e balão "Match 3 in the Clearing Zone!" nítidos.
- **Pausa (Paused/Resume/Restart/Options/Quit)**: nítida; Quit exige 2 toques com a dica "Tap again to quit" (~1 s), funciona (volta ao mapa).

### Desvios (nenhum é da arte 2x)
1. **Tile "Medals 0/15" da Coleção (m03, m03_zoom_medals.png)**: o "0/15" ultrapassa a borda inferior do tile (texto de 2 linhas "Medals"/"0/15" maior que a moldura, ~38 px de largura de tile x 22 px de altura em dp). Esperado: as 2 linhas dentro da moldura (reduzir fonte ou margem). Miniatura da arte final aparece escurecida e pontilhada, esperado no estado bloqueado mas parece ruído; avaliar um escurecimento liso. Dono: Vitral/Ponte (entrada da Coleção, commit 0c9c778).
2. **Idioma misturado no menu em EN (m00, q5)**: o menu mostra "CONTINUE" em EN e "Iniciar"/"Opções" em PT, porque `main_menu.gd:MENU_BUTTON_ART` usa uma única arte PT para play/options/quit, enquanto `CONTINUE_ART` tem {pt,en}. Existe arte EN de "Layer 1/2/3" usada no fim de fase (level_screen.gd:144–146); para "Opções" não achei arte EN no kit (`Opcoes_.png`). Esperado: rótulos no idioma do jogo (via Localizer) ou plaquetas sem texto + label. Fora do escopo 2x, anterior. Dono: Vitral.

## Pendências
- Paisagem no aparelho (menu, L9, Coleção) e o ícone do troféu (só no próximo APK, a Forja instala).
- Gfx dev/PSS: a Forja mede (menu, L9, Coleção).
- Efeitos em jogo (combo, medalha) não revistos nesta rodada.

## Complemento — ícone do troféu (APK 2x + troféu, 10/12)
- Menu retrato (t00_menu.png, zoom em t00_zoom_icons.png): troféu dourado com fitas azuis e rubi no canto sup. dir., ao lado de configurações e ajuda. Nítido, sem serrilhado; escala igual aos vizinhos (~32–34 dp de altura; config e ajuda ~34 dp), alinhado na mesma linha (y≈100 px) e com o mesmo espaçamento. Substitui o retrato da heroína no mesmo lugar.
- Toque no troféu abre a Coleção (t01_after_tap.png); a seta Voltar devolve ao menu.
- Nit: o troféu não tem placa/medalhão como os outros dois ícones (config e ajuda têm moldura dourada); sobre o fundo dourado do lustre fica um pouco mais solto, mas legível. Aceitável.
- Paisagem não testada (aparelho ficou em retrato; não alterei a rotação).

## Complemento — APK r2 (10/12), Note9 retrato, EN
- Mascote/expressões: lobo "?" no L9 e baleia "?" no L10 nítidos em recorte 1:1 (r3_crop_mascot.png, r4_crop_mascot.png); sem corte, ancoragem igual ao r1.
- Fundos de Level: L9 deserto, faixa de fundo sem cartas 693 → 670 de variância do Laplaciano (−3%, equivalente ao r1); L10 vila nítida (r4_crop_bg.png). Cartas 384 e decks limpos. Splash "Loading..." nítido.
- Menu: agora em EN coerente ("CONTINUE / NEW GAME / OPTIONS"); o desvio de idioma misturado do relatório anterior está CORRIGIDO neste APK. Troféu presente.
- Tile "Medals 0/15" da Coleção: não revisto nesta rodada (continua pendente se não foi alterado).
- Paisagem não testada.

## Complemento final — APK R3 (expressões lossy q0,85), Note9, 10/12 (adb 192.168.15.11:5555)
1. **Expressões a 4 px/dp: APROVADO.** Baleia com expressão "raiva" (L10) em recorte 1:1, retrato (s4_crop_mascot.png) e paisagem (u1_crop_mascot.png): contornos nítidos, sem halo, sem ringing, sem blocos nem franja de cor no chapéu/pena/punho; mesma ancoragem. (Antes: lobo e baleia "?" no r2, sem diferença perceptível.)
2. **Tile Medals da Coleção: APROVADO.** "Medals 9/15" em 2 linhas inteiras dentro da moldura (s1_zoom_medals.png); 9 coincide com os 9 heróis desbloqueados e com as 9 medalhas no mapa (níveis 1–9); miniatura da arte final sem o pontilhado anterior (detalhe legível, escurecido). O desvio anterior (0/15 fora da moldura) está CORRIGIDO. Toque no tile com 9/15 não abre nada (esperado: bloqueada até 15).
3. **Paisagem: APROVADO.** Mudei em Opções > Orientação e voltei: Opções, menu, Level 10 (mascote, Zona, poderes, decks) e mapa (medalhas ao lado das estrelas) nítidos e sem corte (u0–u3). Orientação restaurada para Portrait (u5/u6); app deixado no menu, save intacto (27/45).
- **Observação (verificar):** neste APK/sessão as barras do Android (status em cima, navegação embaixo) apareceram sobrepostas em retrato, no menu, Coleção e Level, e persistiram > 8 s (ex.: s1_zoom_medals.png sobre o tile; s5_bot.png sobre a barra inferior do Level). Em paisagem e nos APKs anteriores (r1/r2) ficavam ocultas. Pode ser estado do sistema após a reconexão do adb (barra transitória) ou mudança de imersivo no R3; peço à Forja/dono confirmar. Não afeta a arte.
- Resolvido: idioma do menu em EN coerente (NEW GAME/OPTIONS).
