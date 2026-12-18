# Spec: Levels 16–30 (novas mecânicas) e Modo Memória

> Status: **pronta para implementação** (11/12/2026), com as decisões da §9. A geração de assets no ComfyUI e a orquestração da equipe começam quando o usuário der o start. Ideias aprovadas pelo usuário em 11/12: os três blocos (Névoa, Correntes, Tempestade), o Modo Memória com cartas grandes e um verso novo, e o Coringa com **arte nova** (a carta `crystal` não é usada como Coringa).
> Regras permanentes do projeto valem para tudo abaixo: lógica pura e testável headless (`GameController` e seams do Board), **sem condicional por número de Level** (ADR-0001: tudo vem do JSON), textos só pelo `Localizer` (PT e EN), capturas antes/depois em 640x360, 360x640, 360x800 e 740x360, edição de `.gd`/`.tscn` só com Edit/Write.

## 0. Resumo

| Parte | O que entra | Onde |
|---|---|---|
| A | Levels 16–30 em três blocos de 5, cada um com uma mecânica nova que conversa com o trio e a Clearing Zone | §2–§4 |
| B | Modo Memória: jogo da memória de pares, cartas grandes, verso novo, sem inventário | §5 |
| C | Novos assets: verso, Coringa, cenários, mapa, efeitos e peças de UI | §6 |
| D | Ordem de implementação, testes e decisões abertas | §7–§9 |

Princípio de design: **a dificuldade das fases 16–30 vem da regra, não do tamanho do tabuleiro.** Os tabuleiros ficam no porte das fases 8–12 (cerca de 60–110 cartas), mais legíveis no retrato que os de 25 px das fases 12–15.

## 1. Fundamentos compartilhados

### 1.1 Campo `mechanics` no JSON do Level
Cada mecânica é um bloco opcional dentro de `mechanics`. Ausente = desligada, então os Levels 1–15 não mudam.

```json
{
  "id": "18",
  "difficulty": 10,
  "clearing_capacity": 7,
  "deck": ["..."],
  "time_thresholds": { "three_stars": 240, "two_stars": 410 },
  "mechanics": {
    "veil": { "buried": 0.6, "blind": 3 },
    "joker": { "board": 1 }
  },
  "rewards": [{ "type": "undo", "quantity": 1 }],
  "hero_card": { "id": "l18_frog", "hero": "frog", "art": "card_l18_frog" }
}
```

`LevelValidator` ganha validação de cada bloco (faixas, tipos existentes, coerência com o deck e com a capacidade). `LevelLoader.resolve` repassa `mechanics` ao `GameController`, e o `LevelBoardGenerator` às regras de geração.

### 1.2 Garantia de solução
O `SolvabilityChecker` / `BoardSolvabilitySolver` precisa entender cada mecânica antes que ela vá para um Level, senão o gerador aceita tabuleiros impossíveis. Para cada mecânica, a regra vale para o solver e para o runtime pela **mesma implementação** (como já acontece com `BoardSpatialRules`).
- Mecânicas **determinísticas** (Coringa, correntes, vendaval, invasão) entram no solver como regra.
- A mecânica de **informação escondida** (véu cego) não muda a solução, mas o jogador não vê o que o solver vê. A garantia passa a ser "existe uma solução", nunca "todo palpite vence". Por isso o véu cego tem limite por fase e regras de justiça (§2.1).
- Todo sorteio em jogo (vendaval, invasão) deriva da seed do Level e do número da jogada. O mesmo estado e a mesma sequência produzem o mesmo resultado: replay, Undo e testes continuam determinísticos.

### 1.3 Undo, Hold e Refresh com as mecânicas novas
- **Undo** devolve a carta à origem com o estado de mecânica que ela tinha (uma carta revelada continua revelada; corrente aberta continua aberta). Undo não desfaz vendaval nem invasão já ocorridos.
- **Hold** e **Reserve** tratam o Coringa como carta normal.
- **Refresh** embaralha posições: véu e corrente **acompanham a carta** (são propriedades dela, não da posição).
- Os Nodes da UI precisam respeitar a ordem de toque por camada (correção `fa3f4e1`): toda mecânica que cria ou move carta no tabuleiro passa por `render()`, e o `tests/smoke_board_pick_order.gd` ganha casos com invasão.

### 1.4 Progressão (decisão necessária)
- **Infinito:** hoje `ProgressManager.endless_unlock_level()` deriva do último arquivo em `levels/`. Com o Level 30, quem já venceu o 15 **perderia o Infinito**. Decidido (D-P1): campo explícito `endless_unlock_level: 15` (config, não condicional), preservando os saves atuais.
- **Arte final:** `data/rewards.json` já tem `final_art_1` com 15 medalhas. Proposta: `final_art_2` com 30 medalhas (asset novo, §6).
- **Hero Cards:** uma por Level (16–30), mesma regra de primeira vitória com 3★ (`docs/spec-hero-cards.md`).
- **Mapa:** o mapa atual tem 15 nós. As fases 16–30 ficam numa segunda página do mapa (asset novo, §6), com navegação entre as páginas.

## 2. Bloco Névoa (Levels 16–20)

Tema: o que você não vê. Mecânicas: **véu** e **Coringa**. Na fase 20, o **vendaval** estreia de leve.

### 2.1 Véu
Uma carta velada mostra o **verso** (o mesmo asset novo do Modo Memória) no lugar da face.
- `buried` (0..1): fração das cartas **bloqueadas** que ficam veladas até ficarem livres. Ao liberar, a carta vira com animação (giro no eixo X, como na revelação da Hero Card). Efeito: o jogador planeja sem saber o que há embaixo.
- `blind` (inteiro): número de cartas que continuam veladas **mesmo livres**. Só mostram o tipo ao entrar na Clearing Zone. Efeito: uma aposta que exige espaço livre na zona.
- **Regras de justiça do véu cego:** no máximo 3 por fase; nunca duas cartas cegas do mesmo tipo livres ao mesmo tempo; o solver exige folga de pelo menos 2 espaços na zona no momento de cada carta cega da solução; uma carta cega devolvida por Undo volta **revelada**.
- Cartas do Support Deck nunca são veladas (o topo do deck continua sendo informação confiável).

### 2.2 Coringa
Tipo novo `joker`, com arte nova (§6.2). Não usa a carta `crystal`.
- Na Clearing Zone, o Coringa **completa o primeiro par** que existir (2 cartas do mesmo tipo + Coringa = trio). Se não houver par, ele espera. Quando um par se forma depois, o trio fecha na hora.
- Três Coringas juntos formam um trio entre si.
- Contagem: cada Coringa "substitui" uma carta de algum tipo, então a regra de múltiplo de 3 passa a ser: `(cartas do tipo) mod 3` somado sobre todos os tipos igual ao número de Coringas. O validador e o gerador seguem essa conta.
- `joker.board` (0–3): quantidade no tabuleiro. Coringa no deck fica fora desta versão.
- Visual: ao completar um trio, o Coringa assume a face do tipo por meio segundo antes do burst (efeito "camaleão", §6.2).

### 2.3 Fase a fase
| Level | Herói | Mecânica | Zona | Board (linha de `DifficultyProfile`) |
|---|---|---|---|---|
| 16 | owl (vê no escuro) | véu `buried 0.4` (apresenta) | 7 | ~ L8 |
| 17 | cat | véu `buried 0.6` + 1 Coringa | 7 | ~ L9 |
| 18 | frog | véu `buried 0.6`, `blind 2` | 7 | ~ L10 |
| 19 | mouse | véu `buried 0.7`, `blind 3` + 1 Coringa | 7 | ~ L10 |
| 20 | whale | véu + vendaval leve (§4.1, `every 12`) | 7 | ~ L11 |

## 3. Bloco Correntes (Levels 21–25)

Tema: o que você não pode pegar ainda. Mecânicas: **correntes** e **encomendas do herói**.

### 3.1 Correntes
Uma carta acorrentada pode estar livre, mas não é selecionável até a corrente abrir. Dois tipos, cada um com um cadeado diferente (os cadeados do mapa são a referência de estilo, §6.4):
- **Cadeado de cipó (`vine`):** abre quando um trio **do mesmo tipo** da carta fecha.
- **Cadeado de pedra (`stone`):** mostra um número e abre depois de N trios quaisquer. O número desce a cada trio.
- JSON: `"locks": { "vine": 4, "stone": [{ "count": 2, "trios": 3 }] }`. O gerador escolhe quais cartas recebem corrente (seed), e o solver prova que existe ordem que abre todas.
- Toque numa carta acorrentada: o cadeado treme e o herói reage (`bad_choice`). Não gasta nada.
- Ao abrir: o cadeado se parte com faíscas (efeitos de impacto) e a carta fica normal.

### 3.2 Encomendas do herói
O herói pede, no balão, um objetivo curto: "2 trios de coruja" ou "um trio de leaf em 6 jogadas".
- Uma encomenda por vez, até 3 por fase, definidas no JSON (`"orders": [{ "type": "owl", "trios": 2, "within": 0 }]`; `within` 0 = sem limite de jogadas). Tipo `"any_hero"` aceita qualquer carta de herói.
- Uma placa pequena (§6.5) mostra a mini carta do tipo e o progresso (1/2).
- **Recompensa (D-O1, decidida):** **−10 s no relógio das estrelas** por encomenda cumprida. Isso conversa com as estrelas sem mexer no inventário persistente.
- Falhar ou ignorar não pune. O herói só muda de expressão.
- Não muda a solvabilidade (é bônus, não condição de vitória), então o solver não precisa conhecer.

### 3.3 Fase a fase
| Level | Herói | Mecânica | Zona | Board |
|---|---|---|---|---|
| 21 | boar | 3 correntes de cipó (apresenta) | 7 | ~ L9 |
| 22 | knight | cipó + 1 encomenda | 7 | ~ L10 |
| 23 | rhino | cadeado de pedra (apresenta) + cipó | 7 | ~ L10 |
| 24 | wolf_ranger | pedra + cipó + 2 encomendas + véu `buried 0.4` | 7 | ~ L11 |
| 25 | duck | tudo do bloco + 1 Coringa | 7 | ~ L12 |

## 4. Bloco Tempestade (Levels 26–30)

Tema: o tabuleiro reage a você. Mecânicas: **vendaval**, **invasão** e **zona menor**, combinando tudo o que veio antes.

### 4.1 Vendaval
A cada N jogadas, uma rajada (o efeito de vento que já existe em `scripts/ui/ambient/`, `gust_reveal.gdshader`) atravessa o tabuleiro.
- Efeito: **re-vela** K cartas livres (voltam a mostrar o verso, mas continuam livres).
- Um contador de rajada (§6.5) mostra quantas jogadas faltam. A última jogada antes da rajada faz o contador pulsar.
- JSON: `"gust": { "every": 8, "veil": 2 }`. As cartas atingidas são sorteadas pela seed + número da rajada.
- Undo não desfaz rajada já ocorrida, mas a jogada desfeita conta para trás no contador (o contador é derivado do histórico).

### 4.2 Invasão
A cada N jogadas **sem trio**, a carta do topo de um Support Deck (alternando A e B) cai sobre o tabuleiro, numa camada acima, em posição sorteada pela seed.
- Avisos: o deck da vez treme na jogada anterior. Fechar um trio zera a contagem.
- JSON: `"invasion": { "every": 5 }`. Só ocorre enquanto o deck tem cartas.
- A carta invasora segue as regras de bloqueio (cobre o que estiver embaixo). O solver simula a invasão como regra.
- O efeito é o mesmo da distribuição inicial de cartas (`_deal_fx`), mais poeira de impacto ao pousar.

### 4.3 Zona menor
`clearing_capacity` 6 nas fases 28–30 (já suportado hoje).

### 4.4 Fase a fase
| Level | Herói | Mecânica | Zona | Board |
|---|---|---|---|---|
| 26 | sacer | vendaval `every 8, veil 2` | 7 | ~ L10 |
| 27 | bunny | invasão `every 6` (apresenta) | 7 | ~ L10 |
| 28 | cat_mage | vendaval + invasão + 1 Coringa | 6 | ~ L11 |
| 29 | knight | vendaval + correntes + invasão | 6 | ~ L11 |
| 30 | wolf_knight (final) | todas as mecânicas, 2 Coringas, 1 encomenda | 6 | ~ L12 |

### 4.5 Fora desta versão
**Poder do herói da fase** (sapo troca cartas, coruja revela, etc.): fica para uma segunda etapa, depois de medir as fases 16–30 no Note9.

## 5. Modo Memória

Jogo da memória de **pares**, simples e relaxante, feito para **valorizar a arte** das cartas em tamanho grande. Usa o verso novo (§6.1).

### 5.1 Entrada e progressão
- **Liberado desde o início** (D-M1). A entrada é um **botão dedicado dentro do mapa** de fases (§6.3), visível nas duas páginas do mapa; o menu principal não ganha botão novo.
- **Galeria de 5 mesas**, liberadas em sequência (terminar a mesa N libera a N+1):

| Mesa | Grade retrato / paisagem | Pares | Coringas | Carta no retrato (aprox.) |
|---|---|---|---|---|
| 1 | 3x4 / 4x3 | 6 | 0 | ~105 px |
| 2 | 4x4 / 4x4 | 8 | 0 | ~80 px |
| 3 | 4x5 / 5x4 | 10 | 0 | ~80 px |
| 4 | 4x6 / 6x4 | 12 | 0 | ~70 px |
| 5 | 5x6 / 6x5 | 14 | 2 | ~64 px |

  Comparação: no tabuleiro da campanha as cartas têm no máximo 46 px (25 px nos Levels 12–15). Na Memória elas ficam de 1,4x a 4x maiores.
- Os tipos sorteados vêm dos 14 com arte (sem `crystal`) mais o Coringa na mesa 5. Os pares mudam a cada partida (seed nova, como `randomize_per_attempt`).
- **Sem inventário, sem recompensa e sem derrota** (D-M2): não usa nem gasta poderes, não dá medalha, Hero Card nem estrela. O resultado é só a **pontuação**, com recorde por mesa.

### 5.2 Regras
- Toque numa carta virada para baixo: ela gira e mostra a face. Toque numa segunda: se for o par, as duas ficam abertas com um **selo** (§6.3) e um burst. Se não for, as duas desviram depois de 0,8 s.
- Entrada bloqueada só durante o desvirar (um terceiro toque durante os 0,8 s desvira na hora e abre a nova carta, para não travar quem joga rápido).
- **Coringa:** virado junto com qualquer carta X, revela e fecha o par de X automaticamente (o Coringa sai). Dois Coringas juntos fecham entre si e dão uma **espiada** de 1 s em todas as cartas.
- **Combo:** pares seguidos sem erro usam a placa e o som de combo que já existem (`combo_plate.png`, `docs/spec-combos-results.md`).
- **Pontuação** (sem estrelas): cada par vale **100 × multiplicador do combo** (x1 a x5, o mesmo teto do combo da campanha). Cada tentativa errada tira **10 pontos**, sem deixar o total abaixo de zero. O par fechado pelo Coringa vale como um par normal. O popup `+N` reusa o do Infinito (`_pop_score`). Valores ajustáveis depois do teste no Note9.
- Fim: todas as cartas abertas. Painel de vitória reusado com a pontuação em destaque, a marca de **novo recorde** quando for o caso, e as estatísticas tentativas, tempo e maior combo.

### 5.3 Herói
Um herói por mesa (rodízio entre os 14), à esquerda (paisagem) ou no topo (retrato), menor que na campanha para dar espaço às cartas. Reações com as 4 expressões que já existem: `thinking` no início, `sequence` em combo x3, `bad_choice` depois de 3 erros seguidos. Sem `defeat`. Falas novas no `Localizer` (pool `memory_*`).

### 5.4 Arquitetura
- `MemoryGame` (classe pura, `RefCounted`, sem `Node`): grade, estado de cada carta (`DOWN`, `UP`, `MATCHED`), tentativas, combo, pontuação e seed. Testado headless como o `GameController`.
- `memory_screen.gd` só lê o estado e envia toques. Pausa, voltar e segundo plano seguem `docs/spec-pause-back.md`.
- Save: `memory: { "<mesa>": { "completed": bool, "best_score": n, "best_attempts": n, "best_time": s } }`, migrando saves antigos com bloco vazio.
- O mapa ganha o botão da Memória (§6.3), fora da sequência de nós das fases; tocar nele abre a escolha de mesa, com o recorde de cada uma e as mesas bloqueadas com cadeado.
- Layout responsivo nas 4 resoluções de captura, com a carta no maior tamanho que cabe (sem limite de 46 px, até `MEMORY_MAX_CARD_PX`, proposta 120).

## 6. Novos assets

Direção de arte que todos seguem (igual às cartas e heróis atuais): pintura digital com traço de anime, personagens antropomórficos em ambiente medieval de fantasia, luz quente, **molduras de metal escuro com rebites e ornamentos nos cantos**, interiores de pergaminho, paleta de dourado, azul real e vermelho de estandarte. PNG RGBA, fundo transparente, sem halo, sem sombra projetada, recorte no limite duro do alpha, alta resolução (as cartas hoje têm cerca de 1764 px, depois do upscale 2x). Prioridade **P0** = necessário para a mecânica funcionar; **P1** = diferencial visual.

### 6.1 Verso da carta — P0 (arte do usuário)
- **Arquivo:** `assets/cards/card_back.png`, quadrado no mesmo tamanho das faces.
- **Usado em:** Modo Memória (grande, até ~120 px lógicos), véu e vendaval no tabuleiro (até 24 px lógicos) e Support Deck.
- **Sugestão:** a **mesma moldura** de metal com rebites das faces (a família continua reconhecível). No lugar do pergaminho, veludo azul real com um brasão dourado central: a **garra cruzada com a coroa** do logo Claw & Crown, mais uma flor-de-lis em cada canto do miolo.
- **Requisitos:** precisa ser lido a 24 px (o brasão é a silhueta dominante, com alto contraste) e não pode ser confundido com nenhuma face. O miolo escuro ajuda: todas as faces têm miolo claro.
- **Variante opcional P1:** `card_back_glint.png`, um brilho diagonal para animar o verso no Modo Memória.

### 6.2 Carta Coringa — P0 (arte nova)
- **Arquivo:** `assets/cards/card_joker.png`, mesma anatomia das faces.
- **Recomendação: "O Bufão Camaleão".** Um camaleão antropomórfico vestido de bobo da corte medieval: chapéu de três pontas com guizos, gibão quadriculado, segurando um bastão de bufão (*marotte*) com uma mini coroa. As escamas mudam de cor ao longo do corpo, passando pelas cores das outras cartas. Isso conta a regra sem texto: **ele vira qualquer um**. Nenhum herói atual é réptil, então a silhueta fica única.
- **Alternativas:** (a) Raposa bobo da corte segurando uma máscara de teatro dupla; (b) objeto, no estilo de `heart`/`leaf`: uma máscara de bufão dourada com guizos sobre um baralho em leque.
- **P1:** `card_joker_shimmer.png`, uma camada de brilho multicolorido para o efeito de "assumir a face" (§2.2).

### 6.3 Modo Memória — P0/P1
| Asset | Prioridade | Descrição |
|---|---|---|
| `assets/ui/backgrounds/memory_table.png` + `_portrait` | P0 | Mesa de jogo de uma taverna do reino vista de cima, madeira escura, toalha de veludo verde no centro, velas e moedas nas bordas (o centro fica limpo para as cartas). |
| `assets/ui/map/btn_memory.png` | P0 | Botão dedicado do mapa: medalhão de metal com rebites (família da `top_bar` do mapa) com duas cartas em leque, uma mostrando o verso e outra a face, legível a 44 px de toque. |
| `assets/ui/map/memory_table_select.png` | P1 | Placa de pergaminho da escolha de mesa, com 5 espaços para as mesas e o recorde de cada uma. |
| `assets/ui/fx/memory_seal.png` | P1 | Selo de cera vermelho com a garra e a coroa, carimbado no canto de cada par encontrado. |
| `assets/ui/fx/card_flip_glint.png` | P1 | Faixa de brilho que passa na carta durante o giro. |

### 6.4 Névoa, Correntes e Tempestade — P0/P1
| Asset | Prioridade | Descrição |
|---|---|---|
| `assets/ui/fx/veil_mist.png` (atlas 4x2) | P1 | Fiapos de névoa azulada que escorrem sobre cartas veladas e se dissipam ao revelar. |
| `assets/ui/fx/chain_vine.png` | P0 | Cipó com espinhos cruzando a carta em X, preso por um cadeado de cipó (estilo de `lock_vine` do mapa), legível a 30 px. |
| `assets/ui/fx/chain_stone.png` | P0 | Corrente de ferro com cadeado de pedra que tem um vão para o número (estilo de `lock_stone`). |
| `assets/ui/fx/chain_break.png` (atlas 4x2) | P1 | Elos e lascas se partindo. |
| `assets/ui/fx/gust_leaves.png` (atlas) | P1 | Folhas e poeira carregadas pela rajada (complementa o efeito de clima que já existe). |
| `assets/ui/fx/invasion_dust.png` (atlas) | P1 | Poeira de impacto ao pousar a carta invasora (pode derivar dos `dust_*` de impacto). |

### 6.5 HUD das mecânicas — P0
| Asset | Descrição |
|---|---|
| `assets/ui/hud/order_plate.png` | Placa pequena de pergaminho com moldura de metal, com espaço para a mini carta e "1/2". |
| `assets/ui/hud/gust_counter.png` | Medalhão de bronze com um redemoinho de vento gravado e espaço para o número. |
| `assets/ui/hud/invasion_warning.png` | Marca de alerta (exclamação em escudo vermelho) que pisca sobre o deck da vez. |

### 6.6 Cenários, mapa e recompensas — P0/P1
| Asset | Prioridade | Descrição |
|---|---|---|
| `level_16..20` (paisagem + retrato) | P0 (1 por bloco) / P1 (1 por Level) | **Névoa:** pântano e floresta antiga ao amanhecer com névoa baixa, lanternas e ruínas cobertas de musgo. |
| `level_21..25` | igual | **Correntes:** masmorra e forte de pedra com correntes, cipós invadindo as grades e tochas. |
| `level_26..30` | igual | **Tempestade:** penhasco costeiro e torre do castelo sob uma tempestade, estandartes rasgados, relâmpagos ao longe; a 30 no topo da torre. |
| `assets/ui/map/world_map_2.png` | P0 | Segunda região do mapa no mesmo estilo de `world_map.png` (1920x1080), com caminho para 15 nós passando pelos três biomas. |
| `assets/ui/rewards/final_art_2.png` | P0 | Arte final das 30 medalhas: os 14 heróis reunidos no salão do trono, com o Bufão Camaleão escondido na cena. |
| `assets/ui/hero_cards/card_l16..l30_*.png` | P1 | 15 Hero Cards novas (até chegarem, o retrato do herói é o placeholder, como já acontece hoje). |

Quando a arte for gerada no ComfyUI, cada asset sai com um prompt que repete a direção de arte acima, mais as palavras-chave do item, sempre usando uma carta atual como referência de estilo.

## 7. Ordem de implementação (fatias)

| Fatia | Conteúdo | Depende de |
|---|---|---|
| F1 | `MemoryGame` + tela do Modo Memória + save + botão dedicado no mapa, com placeholder de verso | — |
| F2 | `mechanics` no JSON, validador, `endless_unlock_level`, mapa página 2 (placeholder) | — |
| F3 | Véu (`buried` e `blind`) + Coringa, no domínio, solver, gerador e UI | F2 |
| F4 | Correntes + encomendas | F2 |
| F5 | Vendaval + invasão | F3 |
| F6 | JSONs 16–30, tempos das estrelas, falas e tutorial de cada mecânica no balão do herói (`docs/spec-tutorial.md`) | F3–F5 |
| F7 | Troca dos placeholders pelos assets finais, capturas e QA no Note9 | assets |

F1 e F2 podem andar em paralelo. A arte (§6) anda em paralelo com tudo.

## 8. Testes

- **Domínio headless:** cada mecânica com casos obrigatórios. Véu: revela ao liberar, cego só revela na zona, Undo devolve revelada. Coringa: completa par, espera, 3 Coringas, contagem mod 3. Correntes: cipó abre no trio do tipo, pedra conta trios. Vendaval e invasão: determinismo por seed e número da jogada, contador derivado do histórico.
- **Geração:** `tests/test_level_boards.gd` cobre 1–30. Todos os tabuleiros gerados são solucionáveis com as mecânicas, e `tests/probe_generation.gd` respeita o orçamento de tempo (meta: 30 Levels em até 8000 ms).
- **Ordem de toque:** `smoke_board_pick_order` ganha casos com invasão e vendaval.
- **Modo Memória:** `MemoryGame` (pares, Coringa, espiada, combo, pontuação com piso zero, recorde, liberação da mesa seguinte) e um smoke de tela nas 4 resoluções, incluindo o botão no mapa.
- **Saves:** migração de save antigo (Infinito continua liberado, `memory` vazio).
- **Device:** teste no Note9 de cada bloco (só a Forja instala).

## 9. Decisões

Decididas pelo usuário em 11/12/2026:

| Id | Pergunta | Decisão |
|---|---|---|
| D-P1 | O Infinito continua liberado no Level 15? | **Sim**, com `endless_unlock_level: 15`. |
| D-O1 | Recompensa da encomenda | **−10 s no relógio das estrelas** por encomenda cumprida. |
| D-M1 | Quando e onde liberar o Modo Memória | **Desde o início**, num **botão dedicado dentro do mapa**. |
| D-M2 | A Memória dá recompensa? | **Não, só pontuação** (com recorde por mesa; sem estrelas, medalhas ou poderes). |

Ainda abertas (com proposta):

| Id | Pergunta | Proposta |
|---|---|---|
| D-P2 | Arte final 2 com 30 medalhas? | Sim. |
| D-M3 | Usar as Hero Cards conquistadas como faces numa mesa bônus da Memória | Boa ideia para depois de F1, valoriza a Coleção. |
| D-A1 | Coringa | Bufão Camaleão (§6.2). |
| D-A2 | Cenários 16–30 | 1 por bloco (P0) e variações por Level como P1. |
