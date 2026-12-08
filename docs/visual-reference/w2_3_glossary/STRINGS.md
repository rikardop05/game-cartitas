# W2.3 — Glossário PT (§5): strings alteradas

Arquivo: `scripts/ui/localizer.gd`. Só o valor `pt` mudou; o `en` ficou igual. São 29 chaves.

| Chave | Antes (pt) | Depois (pt) |
|---|---|---|
| reset | Resetar progresso | Apagar progresso |
| instruction | Junte 3 na Clearing Zone! | Junte 3 na Zona de Limpeza! |
| help_text | Combine três cartas iguais para limpá-las na Clearing Zone. / Toque numa carta disponível para enviá-la à Clearing Zone. Se ela encher sem uma combinação, você perde. / Os dois Support Decks dão cartas extras. Hold move as 3 cartas mais antigas para a Reserve, Undo devolve a última carta e Refresh reembaralha o tabuleiro. | Junte três cartas iguais na Zona de Limpeza e elas são removidas. / Toque numa carta disponível e ela vai para a Zona de Limpeza. Se a zona encher sem uma combinação, você perde. / Os dois Baralhos de Apoio dão cartas extras. Poderes: Segurar move as 3 cartas mais antigas para a Reserva, Desfazer devolve a última carta e Embaralhar mistura o tabuleiro. |
| clearing_zone | Clearing Zone | Zona de Limpeza |
| reserve | Reserve | Reserva |
| support_deck | Support Deck | Baralho de Apoio |
| power_hold | Hold | Segurar |
| power_undo | Undo | Desfazer |
| power_refresh | Refresh | Embaralhar |
| endless | Endless | Infinito |
| endless_round | Endless · Rodada %d | Infinito · Rodada %d |
| layout_warning | Layout compactado: cartas abaixo da escala mínima | Tela compacta: cartas abaixo da escala mínima |
| mascot_tip_1 | Travou? Use os Support Decks. | Travou? Use os Baralhos de Apoio. |
| mascot_tip_2 | Hold move 3 cartas à Reserve. | Segurar move 3 cartas à Reserva. |
| mascot_tip_3 | Cartas da Reserve voltam. | Cartas da Reserva voltam. |
| mascot_tip_4 | Undo devolve a última carta. | Desfazer devolve a última carta. |
| mascot_tip_5 | Refresh reembaralha o tabuleiro. | Embaralhar mistura o tabuleiro. |
| mascot_lose_3 | Hold e Undo ajudam. | Segurar e Desfazer ajudam. |
| npc_bear_tip_1 | Travou? Os Support Decks existem por um motivo. | Travou? Os Baralhos de Apoio existem por um motivo. |
| npc_bear_tip_2 | Hold joga as três cartas mais antigas na Reserve. | Segurar joga as três cartas mais antigas na Reserva. |
| npc_bear_tip_3 | Undo é para erros. Não gosto de erros. | Desfazer é para erros. Não gosto de erros. |
| npc_bear_lose_3 | Hold e Undo. Use da próxima vez. | Segurar e Desfazer. Use da próxima vez. |
| npc_whale_tip_1 | Sem vento? Os Support Decks trazem brisa nova. | Sem vento? Os Baralhos de Apoio trazem brisa nova. |
| npc_whale_tip_2 | Hold! Manda as três cartas mais velhas à Reserve. | Segurar! Manda as três cartas mais velhas à Reserva. |
| npc_whale_tip_3 | Undo, amigo, é a segunda chance do marujo. | Desfazer, amigo, é a segunda chance do marujo. |
| npc_duck_tip_1 | Support Decks. Pistas baratas, mas levam a algum lugar. | Baralhos de Apoio. Pistas baratas, mas levam a algum lugar. |
| npc_duck_tip_2 | Hold joga três cartas velhas na Reserve. Sem perguntas. | Segurar joga três cartas velhas na Reserva. Sem perguntas. |
| npc_duck_tip_3 | Undo. Todo mundo toma uma decisão ruim. | Desfazer. Todo mundo toma uma decisão ruim. |
| hero_card_new_title | Nova Hero Card! | Nova Carta de Herói! |

O que ficou de fora de propósito: `title` ("Cartitas Infinity", que é o título), nomes próprios (Sir Valen, Mallard, Marlow, Bruno), "capisce" (fala do personagem urso) e "Menu", que também é palavra em português.

Além disso, `CONTEXT.md` ganhou a linha **PT (UI)** em Level, Clearing Zone, Support Deck, Power, Hold, Undo (termo novo), Refresh (termo novo), Reserve, Endless Mode e Hero Card, mais um parágrafo explicando a regra.

Capturas: `before/` e `after/` (Ajuda no menu e no Level, Settings no menu e no Level, em PT e EN; HUD do L1 em PT em 360x640/740/800 com a zona vazia (`hud0`, mostra o balão) e com 2 cartas; e em paisagem 640x360/740x360/640x480).

## Rodada 2 (depois da revisão da Lupa, `docs/qa/review_W2.3_glossary.md`)
- Nit da Ajuda: as duas primeiras frases do `help_text` foram reescritas sem ênclise, então a linha não quebra mais em "enviá-/la". Capturas: `after/after2_help_pt_*`.
- Captura que faltava: a revelação da Carta de Herói em PT e EN, retrato e paisagem (`after/after_reveal_*`). O título "Nova Carta de Herói!" cabe em uma linha nas duas orientações.
