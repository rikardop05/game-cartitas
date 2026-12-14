# Levels 16–30 e Modo Memória — rascunho de textos (pt / en)

Status: **rascunho para revisão e entrada no `Localizer` pelo Cobre**. Nada deste arquivo foi aplicado em `scripts/ui/localizer.gd`.
IDs de Hero Card conferidos em `levels/level_16.json` .. `levels/level_30.json` (14/12/2026). Se o Basalto mudar um `hero_card.id`, usar o ID novo nos dois lugares (`_name` e `_lore`).

Glossário seguido (CONTEXT.md): Nível, Zona de Limpeza, Baralho de Apoio, Poder, Segurar, Desfazer, Embaralhar, Reserva, Herói, Carta de Herói, Coleção, Pontos, Infinito. Nas falas, o tom segue as linhas atuais do herói e do tutorial: frases curtas, imperativas e calorosas.

## 1. Hero Cards 16–30 (`hero_card_<id>_name` e `hero_card_<id>_lore`)

Tamanho e tom alinhados às cartas 01–15: nome curto (2 a 5 palavras), lore de uma frase. As cartas 16–30 são os mesmos heróis das cartas 01–15, agora com um título do bioma (Névoa 16–20, Correntes 21–25, Tempestade 26–30); Sir Valen aparece no L22 e no L29, diferenciado só pelo título. Gênero gramatical segue a carta original (Olívia, Mira, Lia e Mística no feminino).

| Chave | pt | en |
|---|---|---|
| `hero_card_l16_owl_name` | Olívia, a Vigia da Névoa | Olivia the Veilwatcher |
| `hero_card_l16_owl_lore` | Olívia enxerga cada carta escondida através da névoa mais densa da floresta. | Olivia spots every hidden card through the thickest forest mist. |
| `hero_card_l17_cat_name` | Mira, a Sussurradora | Mira the Whisperer |
| `hero_card_l17_cat_lore` | Mira desliza entre as cartas veladas sem fazer uma única folha farfalhar. | Mira slips between veiled cards without making a single leaf rustle. |
| `hero_card_l18_frog_name` | Sapo Rin, o Guardião da Névoa | Rin the Mist Warden |
| `hero_card_l18_frog_lore` | Rin salta sobre cartas cegas e confia nos sinais silenciosos do pântano. | Rin leaps over blind cards and trusts the swamp's quiet signs. |
| `hero_card_l19_mouse_name` | Pipo, o Batedor | Pipo the Pathfinder |
| `hero_card_l19_mouse_lore` | Pipo mapeia cada trilha escondida antes que a névoa da manhã se levante. | Pipo maps every hidden trail before the morning fog lifts. |
| `hero_card_l20_whale_name` | Capitão Marés, o Navegante da Névoa | Captain Tides the Mist Navigator |
| `hero_card_l20_whale_lore` | Capitão Marés flutua sobre as copas da floresta, abrindo a névoa com seu canto. | Captain Tides drifts above the forest canopy, parting the fog with a song. |
| `hero_card_l21_boar_name` | Brutus, o Rompe-Correntes | Brutus the Chainbreaker |
| `hero_card_l21_boar_lore` | Brutus arrebenta correntes de ferro com um bufo e uma investida teimosa. | Brutus snaps iron chains with one snort and a stubborn charge. |
| `hero_card_l22_knight_name` | Sir Valen, o Vigia das Correntes | Sir Valen the Chain Warden |
| `hero_card_l22_knight_lore` | Sir Valen guarda as chaves da masmorra e nunca quebra uma promessa. | Sir Valen guards the dungeon keys and never breaks a promise. |
| `hero_card_l23_rhino_name` | Rocco, o Preso na Pedra | Rocco the Stonebound |
| `hero_card_l23_rhino_lore` | Rocco conta cada trio até que os cadeados de pedra finalmente se partam. | Rocco counts every trio until the stone locks finally crack. |
| `hero_card_l24_wolf_ranger_name` | Fenrik, o Patrulheiro das Correntes | Fenrik the Chain Ranger |
| `hero_card_l24_wolf_ranger_lore` | Fenrik rastreia encomendas perdidas pelas celas mais escuras do forte. | Fenrik tracks stolen orders through the darkest cells of the keep. |
| `hero_card_l25_duck_name` | Detetive Mallard, o Carcereiro | Detective Mallard the Jailer |
| `hero_card_l25_duck_lore` | Detetive Mallard mantém as chaves da masmorra a tilintar e as encomendas em dia. | Detective Mallard keeps the dungeon keys jingling and the orders on time. |
| `hero_card_l26_sacer_name` | Sacer, o Invocador da Tempestade | Sacer the Stormcaller |
| `hero_card_l26_sacer_lore` | Sacer lê os trovões e avisa quando a próxima rajada está perto. | Sacer reads the thunder and warns when the next gust is near. |
| `hero_card_l27_bunny_name` | Lia, a Saltadora da Tempestade | Lia the Storm Hopper |
| `hero_card_l27_bunny_lore` | Lia salta entre as cartas que caem antes que o vento a alcance. | Lia hops across falling cards before the wind can catch her. |
| `hero_card_l28_cat_mage_name` | Mística, a Gata Maga da Tempestade | Mystica the Storm Cat Mage |
| `hero_card_l28_cat_mage_lore` | Mística chama relâmpagos para limpar o tabuleiro num clarão. | Mystica calls lightning to clear the board in one bright flash. |
| `hero_card_l29_knight_name` | Sir Valen, o Guarda-Tempestade | Sir Valen the Stormguard |
| `hero_card_l29_knight_lore` | Sir Valen segura o estandarte firme enquanto a tempestade castiga as muralhas. | Sir Valen holds the banner high while the storm batters the walls. |
| `hero_card_l30_wolf_knight_name` | Lupus, o Rei da Tempestade | Lupus the Storm King |
| `hero_card_l30_wolf_knight_lore` | Lupus reúne todos os heróis sob a coroa enquanto o trovão ruge sobre a torre. | Lupus rallies every hero beneath the crown as thunder rolls over the tower. |

## 2. Tutorial curto no balão do herói (primeira vez de cada mecânica)

Chaves propostas no padrão `tut_*` (mesmo prefixo das falas do tutorial existente). Uma ou duas frases curtas para caber no balão, dizendo o que fazer. Ordem sugerida de estreia entre parênteses.

| Chave | Quando aparece | pt | en |
|---|---|---|---|
| `tut_veil_buried` | Primeiro véu `buried` (L16) | Cartas cobertas pelo véu escondem a face. Libere as de cima para revelá-las. | Veiled cards hide their face. Clear the ones on top to reveal them. |
| `tut_veil_blind` | Primeiro véu cego `blind` (L18) | Deixe espaço na Zona de Limpeza: cartas cegas só mostram o tipo ao entrar nela. | Leave room in the Clearing Zone: blind cards only show their type once they enter it. |
| `tut_joker` | Primeiro Coringa (L17) | O Coringa completa o primeiro par que houver na Zona de Limpeza. Com três Coringas, eles fecham um trio. | The Joker completes the first pair in the Clearing Zone. Three Jokers form a trio together. |
| `tut_lock_vine` | Primeira corrente de cipó (L21) | Carta com cadeado de cipó só abre quando você fecha um trio do tipo dela. | A card with a vine lock only opens when you clear a trio of its type. |
| `tut_lock_stone` | Primeiro cadeado de pedra (L23) | O cadeado de pedra mostra quantos trios faltam. Feche trios quaisquer para abri-lo. | The stone lock shows how many trios are left. Clear any trios to open it. |
| `tut_order` | Primeira encomenda do herói (L22) | O herói pede uma encomenda. Cumpra o pedido para ganhar 10 segundos a mais nas estrelas. | The Hero asks for an order. Fulfill it to earn 10 extra seconds for the stars. |
| `tut_gust` | Primeiro vendaval (L20) | A cada rajada, algumas cartas livres voltam a ficar veladas. Elas continuam livres para tocar. | At each gust, some free cards turn veiled again. They stay free to tap. |
| `tut_invasion` | Primeira invasão (L27) | Sem um trio, uma carta cai do Baralho de Apoio e cobre o tabuleiro. Feche um trio para zerar a contagem. | Without a trio, a card drops from the Support Deck and covers the board. Clear a trio to reset the count. |
| `tut_small_zone` | Primeira Zona de Limpeza menor (L28) | A Zona de Limpeza está menor. Planeje cada toque antes de enchê-la. | The Clearing Zone is smaller. Plan each tap before it fills up. |

## 3. Chaves de UI (Modo Memória e paginação da Coleção)

`memory_*` já estão no `localizer.gd`; `collection_page`, `collection_prev_page` e `collection_next_page` ainda faltam.

| Chave | pt | en |
|---|---|---|
| `memory_title` | Memória | Memory |
| `memory_tip` | Jogo da memória de pares | Pair-matching memory game |
| `memory_table` | Mesa %d | Table %d |
| `memory_locked_hint` | Complete a Mesa %d para liberar | Complete Table %d to unlock |
| `memory_complete` | Mesa concluída! | Table complete! |
| `memory_attempts` | Tentativas | Attempts |
| `memory_back_to_tables` | Voltar às mesas | Back to tables |
| `collection_page` | %d/%d | %d/%d |
| `collection_prev_page` | Página anterior | Previous page |
| `collection_next_page` | Próxima página | Next page |
