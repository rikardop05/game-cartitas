# Spec: Tutorial, aba "Como jogar" e dicas do mascote (W4.1, W4.2, W4.3)

> Ciclo `docs/plan-qa-report-2026-12.md`, Onda 4, papel Gameplay & Tutorial.
> Status: **aprovado em 08/12/2026.** Q1 a Q5 seguem as recomendações: tabuleiro próprio, Desfazer de graça, "Rever tutorial" só no menu, sem liga/desliga de dicas, e a pata entregue.
> As regras permanentes do plano (§3) valem para tudo abaixo: sem condicional por número de Level (ADR-0001), textos só pelo `Localizer`, nada de placeholder visual, capturas antes/depois em 640x360, 360x640, 360x800 e 740x360, em PT e EN.

## 1. O que já existe (base conferida no código)

| Peça | Onde | O que aproveitar |
|---|---|---|
| Mascote com balão | `scripts/ui/mascot.gd` | `say(event)`, `say_text(text, seconds, event)`, `hide_bubble()`, `bubble_active()`, humores (`Mood`), `free_bounds` (o balão nunca entra no tabuleiro), cooldown por evento (`EVENT_COOLDOWNS`). |
| Seletor de falas | `scripts/ui/mascot_lines.gd` | Família neutra `"hero"`, sacola sem repetição por pool, `idle_tip` (11 dicas) e `idle_tip_endless` (10, sem a dica de estrelas). |
| Dica por tempo | `mascot.gd` `_process` / `TIP_DELAY` | Hoje sai uma dica aleatória a cada **10–14 s mesmo com o jogador ativo**. É isso que a W4.3 troca. |
| Linha de instrução | `level_screen.gd` `_say_instruction()` | "Junte 3 na Zona de Limpeza!" na abertura do Level, sumindo sozinha (`INSTRUCTION_SECONDS`). Depois sai uma fala `intro`. |
| Ajuda | `scripts/ui/help_panel.gd` | Um construtor só para o menu ("?") e o Level (HUD e Configurações). Arte do pack Collection: véu, `title_plaque_empty`, `description_board`, X vermelho. No Level, abrir a Ajuda já pausa o controlador. |
| Toque recusado | `level_screen.gd` `_apply_move` | Hoje só a Zona cheia dá retorno (`_flash_zone_full` + `zone_warning`). Carta coberta é `Button.disabled` e não gera evento (é a W2.6). |
| Dados do Level | `levels/level_N.json`, `LevelLoader` | `LevelLoader.resolve` aceita `difficulty`, `layout` ou uma lista `cards` pronta. `load_all_level_ids` só lista `level_*.json`, então um `levels/tutorial.json` **não entra no mapa**. |
| Estoque de poderes | `GameController.start_level(level, inventory)` | O `PowerManager` recebe **o mesmo dicionário** do inventário salvo; o Infinito já passa um estoque próprio (`power_stock`). O tutorial faz o mesmo e não mexe no inventário da campanha. |

## 2. W4.1: Tutorial interativo

### 2.1 Decisão de formato (recomendação)

**Tabuleiro próprio e curto**, separado da Fase 1, descrito em dado (`levels/tutorial.json`). Ele não conta estrelas, não dá recompensa nem Carta de Herói e não aparece no mapa.

Por que não guiar dentro da Fase 1:
- O relógio e as estrelas da Fase 1 (3★ em 45 s) seriam prejudicados pelas pausas de explicação, e a Carta de Herói da fase exige 3★.
- Rever o tutorial pela Ajuda não pode mexer no progresso da campanha.
- Um tabuleiro pequeno e fixo garante a trinca acessível e o passo do poder em 60–90 s.

Alternativa (se o usuário preferir): guiar a primeira partida da Fase 1, com o relógio parado até o fim do roteiro. Custa mais exceções no HUD e no salvamento. **Pergunta Q1.**

### 2.2 Quando aparece

- **Gatilho:** o primeiro toque em **Jogar** no menu, quando `progress.tutorial_done == false`. Não depende de número de Level.
- **Saves antigos:** se o save já tem qualquer Level concluído, `tutorial_done` vira `true` **na migração v1→v2 do save versionado (W3.5, Forja)**, e o tutorial não aparece sozinho. A regra **não** fica em `from_dict`, para não reativar nem desativar o tutorial de quem já o pulou.
- **Fim ou Pular:** grava `tutorial_done = true`. Na primeira execução segue para o Level indicado em `tutorial.json` (`"next": "1"`, dado e não código). Quando revisto pela Ajuda, volta à tela de onde veio.
- **Rever:** botão **"Rever tutorial"** na aba Como jogar da Ajuda do **menu**. Na Ajuda do Level o botão não aparece, para não abandonar a partida (**Pergunta Q3**).

### 2.3 Dados: `levels/tutorial.json`

```json
{
  "id": "tutorial",
  "mode": "tutorial",
  "next": "1",
  "clearing_capacity": 7,
  "power_stock": { "hold": 0, "undo": 1, "refresh": 0 },
  "board": "...tabuleiro pequeno: 3 tipos x 3 cartas, 2 camadas, decks vazios...",
  "steps": [ "...ver 2.4..." ]
}
```

- **Tabuleiro:** cerca de 9 cartas, 3 tipos, 2 camadas, com pelo menos uma carta coberta visível. Ele precisa caber nos dois envelopes (retrato 332x264 e paisagem 466x214). A forma de descrevê-lo (lista `cards` à mão validada nos dois envelopes, ou uma linha nomeada do `DifficultyProfile` com seed fixa) fica para a implementação. A regra que não muda: **os alvos de cada passo são calculados pelo estado** (qual tipo tem 3 cartas livres, qual carta está coberta), e não por ids fixos. Assim o roteiro sobrevive a qualquer ajuste do gerador.
- **Estoque próprio** (`power_stock`): o Desfazer do tutorial é de graça e o inventário da campanha não muda. Um teste confere isso.
- **Sem relógio e sem estrelas:** a placa de estrelas e o relógio não aparecem, e o espaço deles fica vazio para o layout não mudar. Não há derrota por tempo.
- **Fim:** limpar a mesa não abre o painel de vitória. Sai uma fala de despedida do mascote e a tela segue para `next`.

### 2.4 Roteiro (alvo: 60–90 s)

Cada passo tem um **texto** (chave do Localizer), um **alvo** destacado e uma **condição para avançar**. Durante os passos guiados, só o alvo aceita toque. Um toque fora dele não é punido: o destaque pulsa e o texto se repete.

| # | Texto (PT / EN) | Alvo | Avança quando | ~s |
|---|---|---|---|---|
| 1 | "Olá! Vou te mostrar como jogar." / "Hi! Let me show you how to play." | nenhum (toque em qualquer lugar) | toque | 5 |
| 2 | "Toque numa carta livre para levá-la à Zona de Limpeza." / "Tap a free card to send it to the Clearing Zone." | 1 carta livre de um tipo com 3 livres | a carta entra na Zona | 8 |
| 3 | "Agora ache mais duas iguais!" / "Now find two more of the same!" | as outras 2 do mesmo tipo, uma por vez | a trinca acontece (burst e shake reais) | 12 |
| 4 | "Trinca! Três iguais somem da Zona." / "A trio! Three of a kind clear the Zone." | Zona de Limpeza | toque | 6 |
| 5 | "Se a Zona encher sem trinca, você perde." / "If the Zone fills up with no trio, you lose." | Zona de Limpeza | toque | 6 |
| 6 | "Cartas escuras estão cobertas. Libere as de cima primeiro." / "Dark cards are covered. Clear the ones on top first." | 1 carta coberta (se o jogador tocar nela, sai o feedback da W2.6) | toque | 7 |
| 7 | "Pegue esta carta." / "Take this card." | 1 carta livre que **não** forma par na Zona | a carta entra na Zona | 6 |
| 8 | "Ops! Desfazer devolve a última carta." / "Oops! Undo brings back the last card." | botão Desfazer | Desfazer usado | 8 |
| 9 | "Agora é com você: limpe a mesa!" / "Now it's your turn: clear the table!" | nenhum, jogo livre | mesa limpa | 15–25 |
| 10 | "Muito bem! Vamos à primeira fase." (ou "Pronto!" quando revisto) / "Well done! On to the first Level." ("All set!") | nenhum | 2,5 s ou toque | 3 |

- Os passos ficam no JSON (`steps`) com `text`, `target` (`free_triple_card`, `zone`, `covered_card`, `free_unpaired_card`, `power:undo`, `none`) e `until` (`tap`, `card_to_zone`, `match`, `power:undo`, `board_clear`). A tela só conhece esses tipos, não o roteiro.
- Os Baralhos de Apoio, Segurar e Embaralhar ficam para a aba Como jogar (2.6), para o tutorial caber em 90 s.
- Os poderes que não estão no passo ficam desabilitados com o visual atual de saldo zero.

### 2.5 Apresentação

- **Texto:** no balão do mascote (`Mascot.say_text`), que fica aberto até o passo mudar, dentro da `instruction_area`, como a linha de instrução de hoje. Cada texto tem no máximo 2 linhas no balão em 360x640.
- **Arte do balão (P-2, entregue em 08/12):** `assets/ui/speech/speech_bubble.png`, 2172x724 RGBA. É uma placa de pergaminho com borda dourada, folhas nos cantos e um rubi em cada lateral. Ela substitui o `StyleBoxFlat` do `Mascot` e o da `InstructionBubble` do `level_screen`. O tutorial e as dicas (W4.3) herdam a mesma peça.
  - **9-slice na resolução da fonte:** margem de ~400 px à esquerda e à direita e ~270 px em cima e embaixo. As medidas finais são conferidas no import pelo alfa.
  - **Esticar só na horizontal.** A altura nunca passa pelo 9-slice, porque os rubis laterais deformam. A escala vem da altura: o balão é desenhado numa altura fixa por número de linhas (1 ou 2), e a largura cresce com o texto pelo trecho central.
  - **Tamanho:** a escala é escolhida para que o miolo de pergaminho (mais ou menos y 260–500 da fonte) caiba as linhas na fonte do balão. As laterais fixas ficam com uns 40 px de design cada para 2 linhas. A largura mínima do balão passa a ser a soma das duas laterais, conferida nas 4 vistas.
  - **Texto longo:** quando o texto não cabe em 2 linhas na largura disponível, a fonte encolhe até o mínimo legível. A altura nunca cresce, e as falas são escritas para caber.
  - **Margem transparente:** a fonte tem margem transparente em cima e embaixo (a placa visível vai de y ~160 a ~575). O posicionamento (`_place_bubble`, `free_bounds`, o teste de não cobrir o tabuleiro) usa o retângulo **visível**, não o da textura.
  - **Rabicho:** ainda volta ao artista (precisa de borda dourada). **Até ele chegar, o balão novo não tem rabicho**: o rabicho atual desenhado por código (contorno marrom) destoaria da borda dourada. Quando a arte chegar, ela entra como peça separada ancorada na borda de baixo ou na lateral, sem mudar o 9-slice.
  - **Quem faz:** o `Mascot` é do meu escopo (W4.3), então a troca vai junto com as dicas. A `InstructionBubble` fica em `level_screen.gd`, que é compartilhado, e o orquestrador é avisado antes. `smoke_tutorial_bubble` passa a conferir o retângulo visível nas 3 vistas, PT/EN.
- **Destaque do alvo:** um véu escuro (shader com recorte suave) com um recorte sobre o alvo, mais o `assets/ui/fx/impact/ring.png` dourado pulsando em volta e a pata. Para Zona e botões, o recorte segue o retângulo real do nó.
  - *Implementação (08/12):* as molduras citadas antes (`card_available_frame.png` e `card_frame_selected.png`) não servem de contorno: a primeira é uma pedra cheia e a segunda tem o centro roxo preenchido. Por isso o destaque ficou com véu + anel + pata, sem pedido de asset novo.
- **Texto do tutorial (implementação):** o tutorial tem o próprio `SpeechBubble` (`scripts/ui/speech_bubble.gd`, a arte nova sem rabicho), em vez do balão do mascote. Em paisagem o balão do mascote fica sobre a barra da Zona e some quando há cartas nela, então não serve aqui. A placa vai para a primeira faixa livre que não cubra o alvo nem as cartas da Zona: a `instruction_area`, o topo ou o pé do tabuleiro.
- **Tabuleiro por envelope (implementação):** o gerador monta o tabuleiro para o envelope real de cada aparelho, e uma seed só não garante a lição em todos (em 740x360 a seed 7005 não tinha trinca livre). `TutorialDirector.load_board` tenta a partir da seed do JSON, até 60 seeds seguidas, e usa o primeiro tabuleiro com uma trinca toda livre e pelo menos uma carta coberta. É determinístico por envelope. O `smoke_tutorial` confere 8 envelopes medidos (360x640, 360x740, 360x800, 412x915, 640x360, 740x360, 800x360, 480x360).
- **Sem estrelas, relógio e logo (implementação):** em vez de deixar o espaço vazio, `StarsPill`, `ClockPill` e `Logo` ficam ocultos, e a placa Pular ocupa o lugar do logo. Isso é reaplicado a cada reconstrução do layout.
- **Indicador de toque: entregue (A-1)** em `assets/ui/tutorial/pointer_paw.png`. É uma pata com luva apontando, 512x512, com a ponta do dedo no canto superior esquerdo.
  - **Posição:** o pivô é a ponta do dedo, cerca de (8%, 8%) da imagem, e ela fica sobre o centro do alvo. O corpo da pata vai para baixo e para a direita.
  - **Tamanho:** ~44 px de lado em 640x360 e 360x640.
  - **Movimento:** só há um quadro, então o "toque" é um tween de escala e posição (aproxima uns 4 px e encolhe para 0,92 a cada 1,2 s), junto com o `ring.png` expandindo no alvo.
  - **Alvo perto da borda direita ou de baixo:** a pata é espelhada (`flip_h`/`flip_v`) para não sair da tela, com o pivô espelhado junto.
  - Nada é desenhado por código.
- **Pular:** placa `collection/generated/menu_plate_blank.png` com "Pular tutorial" (`tut_skip`) pelo Localizer, no lugar do logo do HUD, com 44 px ou mais de toque e fora da área do recorte. Sem confirmação, porque dá para rever pela Ajuda.
- **Humor do mascote:** HAPPY nos passos de explicação e na trinca, IDLE no jogo livre.

### 2.6 Integração com outros papéis

- **Pausa e voltar (W1.1 e W1.2, Fluxo & Input):** ESC ou voltar abre a pausa normal. A pausa do tutorial tem "Pular tutorial" no lugar de "Reiniciar". Isso é combinado com o dono da pausa antes de codar.
- **Carta coberta (W2.6, meu):** o passo 6 usa o mesmo feedback (shake curto e som seco). A dica "carta coberta" da W2.6 não aparece durante o tutorial.
- **`level_screen.gd`** também é editado por outros papéis. Os ganchos ficam pequenos e são avisados ao orquestrador: um filtro em `_accepts_taps`/`_on_power` (o diretor permite o toque?) e eventos `card_to_zone`, `match`, `power_used` e `refused_tap` para o diretor. A lógica do roteiro mora em `scripts/ui/tutorial/tutorial_director.gd`, com a parte pura (avanço de passos e escolha de alvo pelo estado) testável sem cena.
- **Save (W3.5, Build): combinado com a Forja em 08/12.**
  - O save ganha o inteiro `version` no topo. Um save sem o campo é v1, e o W3.5 introduz `SAVE_VERSION = 2`.
  - A **migração v1→v2 é da Forja** (`save_manager.gd`): preenche `tutorial_done` (true se algum `levels[*].completed`) e `hints_seen = {}` quando faltarem.
  - **Eu** adiciono as chaves em `ProgressManager.to_dict`/`from_dict` com esses nomes exatos, `tutorial_done: bool` e `hints_seen: Dictionary String->int`. O `from_dict` é tolerante: `data.get(chave, padrão)`, `hints_seen` que não seja Dictionary vira `{}` e os valores passam por `int()`. Ele não tem a regra de migração.
  - O backup/rollback copia o arquivo inteiro, então cobre as duas chaves.
- **Pausa (W1.1, Fluxo & Input): combinado com o Ponte em 08/12** e registrado em `docs/spec-pause-back.md`.
  - O menu de pausa recebe um `Callable` opcional `skip_action`, injetado por `level_screen.set_pause_skip_action(callable)` antes ou depois do `_ready`. É dado, não número de Level.
  - Com o `skip_action` válido, Reiniciar vira "Pular tutorial" (`tut_skip`), sem confirmação. No tutorial, Sair também não pede confirmação, porque conta como pular.
  - **Assinatura:** `skip_action.call(exit_to_menu: bool)`. Ele grava `tutorial_done` e **faz ele mesmo a única troca de cena**. Pular chama com `false` e vai ao destino do tutorial (`next`, ou a origem quando revisto). Sair chama com `true` e vai ao menu. A pausa não chama `go_to_map`/`go_to_menu` depois, para não haver duas trocas de cena no mesmo frame.
  - ESC, o voltar do Android e a auto-pausa funcionam iguais ao Level.
- **Glossário (W2.3, UI):** os textos já usam os termos PT do §5.

### 2.7 Aceite

- Um jogador novo completa a primeira trinca guiado, nas duas orientações, por toque e por mouse.
- **Pular** em qualquer passo leva ao destino certo e grava `tutorial_done`. O tutorial não aparece de novo, nem depois de reiniciar o app.
- Um save com Level concluído não vê o tutorial sozinho.
- Rever pela Ajuda do menu funciona e não altera progresso, inventário nem estrelas.
- Duração medida entre 60 e 90 s num percurso sem erro.
- **Testes:** `tests/smoke_tutorial.gd` (percurso completo simulado, Pular em cada passo, persistência, inventário intacto, save antigo) e unidade do diretor (alvos por estado). Capturas de cada passo em 640x360, 360x640, 360x800 e 740x360, PT e EN, mais o percurso no Note9.

## 3. W4.2: Aba "Como jogar" na Ajuda

- **Abas:** "Regras" (o texto de hoje, `help_text`) e "Como jogar", logo abaixo da placa de título. Arte: `assets/ui/settings/option_normal.png` (aba inativa) e `option_highlight.png` (aba ativa), as mesmas peças de opção do Settings, com rótulo pelo Localizer. Se o revisor achar que elas não funcionam como aba, vira **pedido de asset A-2** (par de abas no estilo do `description_board`).
- **Conteúdo:** 5 vinhetas curtas, uma por vez dentro do `description_board`, cada uma com um palco animado em loop (2–4 s) e uma legenda de 1–2 linhas:
  1. Tocar numa carta livre, que voa até a Zona.
  2. Três iguais somem, com o `combo_burst` real.
  3. Uma carta coberta (escurecida) não sai até liberar a de cima.
  4. Os Baralhos de Apoio dão cartas extras.
  5. Os poderes: Segurar, Desfazer e Embaralhar, com os ícones reais do HUD.
- **Palco:** só arte real (faces de carta dos packs, moldura da Zona, ícones dos poderes, atlas do burst), animada com tweens. Nada de forma desenhada por código.
- **Navegação:** troca automática a cada ~5 s, toque no palco avança, e pontos de página com `collection/star_filled.png` e `star_outline.png` em escala pequena. Sem seta nova.
- **"Rever tutorial":** placa em branco com texto do Localizer, só na Ajuda do menu (ver 2.2).
- **Código:** `HelpPanel.build` ganha as abas sem mudar o layout medido de hoje (placa, quadro e X nos mesmos retângulos). As vinhetas ficam em `scripts/ui/tutorial/how_to_play.gd`. O texto da aba Regras continua de quem cuida da W2.3.
- **Aceite:** abas trocáveis por toque, mouse e teclado. Vinhetas legíveis em 360x640 e 640x360, PT e EN. Nada sai do `description_board`. `smoke_help` estendido para as duas abas.

## 4. W4.3: Dicas do mascote por inatividade ou erro

### 4.1 Inatividade (substitui o timer de 10–14 s)

- O contador **zera a cada ação do jogador** (toque aceito ou recusado, poder, baralho). A dica sai após **N = 8 s parado** (`IDLE_HINT_SECONDS`, constante a calibrar no aparelho). Depois de uma dica, a próxima por inatividade exige mais 16 s parado.
- **A dica é escolhida pelo estado**, em ordem, por uma classe pura (`scripts/ui/mascot_hints.gd`, testável sem cena):
  1. Zona com um par e a terceira carta livre no tabuleiro: "Duas iguais? Ache a terceira!" (`mascot_tip_9`)
  2. Zona com 5 ou mais cartas: "Não entupa a zona." (`mascot_tip_7`)
  3. Nenhuma trinca alcançável e um Baralho de Apoio com cartas: "Travou? Use os Baralhos de Apoio." (`mascot_tip_1`)
  4. Nenhuma trinca alcançável, baralhos vazios e poder com saldo: dica do poder útil (`mascot_tip_2`, `_4` ou `_5`)
  5. Senão: a sacola `idle_tip` / `idle_tip_endless` de hoje.
- As chaves continuam as atuais. Só muda **quando** e **qual** sai.

### 4.2 Erro

| Erro | Dica | Limite |
|---|---|---|
| Toque em carta coberta (W2.6) | "Essa carta está coberta. Libere as de cima!" (`hint_covered`) | só as **3 primeiras vezes** no total (persistido) |
| Toque recusado com a Zona cheia | `zone_warning` de hoje | cooldown atual (6 s) |
| Poder com saldo zero | motivo mostrado pela W2.2 (UI) | o mascote **não** repete o que a W2.2 já mostra |
| Baralho vazio tocado | "Esse baralho acabou." (`hint_deck_empty`) | 1 vez por Level |

### 4.3 Anti-spam (vale para tudo acima)

- No máximo **1 dica a cada 12 s**, somando inatividade e erro. Trinca, aviso e poder continuam com as regras de hoje.
- Nenhuma dica nos primeiros 3 s após a instrução de abertura, durante o tutorial, com pausa, Ajuda ou Configurações abertas, ou depois do fim.
- No máximo 6 dicas por Level ou rodada.
- O contador das 3 primeiras vezes fica em `progress.hints_seen` (`{"covered_card": n}`).
- **Pergunta Q4:** uma opção "Dicas do mascote" liga/desliga nas Configurações? A recomendação é **não neste ciclo**, porque as regras acima já seguram o volume.

### 4.4 Aceite

- A dica aparece após 8 s parado ou logo após o erro, e nunca duas em menos de 12 s.
- Jogando sem parar, nenhuma dica por inatividade aparece. Hoje aparece uma a cada 10–14 s.
- **Testes:** unidade de `MascotHints` (escolha por estado, limites) e `smoke_tutorial_bubble` estendido com as chaves novas (o balão nunca cobre o tabuleiro, nas 3 vistas, PT/EN).

## 5. Pedidos de asset

| ID | Asset | Uso | Sem ele |
|---|---|---|---|
| A-1 | **Entregue em 08/12:** `assets/ui/tutorial/pointer_paw.png` (512x512, 1 quadro) | Indicar o alvo no tutorial | n/a |
| A-2 | Par de abas (ativa/inativa) no estilo do `description_board` | Abas da Ajuda | `option_normal` / `option_highlight` do Settings, se o revisor aprovar |
| P-2 (já no plano) | **Placa entregue em 08/12:** `assets/ui/speech/speech_bubble.png` (2172x724, 9-slice só na horizontal). **O rabicho ainda está com o artista** (falta a borda dourada) | Balão do mascote, do tutorial e da instrução | Sem rabicho até a arte chegar |

## 6. Perguntas para o usuário

- **Q1:** Tutorial num **tabuleiro próprio curto** (recomendado) ou guiando a primeira partida da Fase 1?
- **Q2:** O poder ensinado é o **Desfazer**, de graça (recomendado), ou outro?
- **Q3:** "Rever tutorial" fica **só na Ajuda do menu** (recomendado) ou também na Ajuda do Level (o que abandona a partida, com confirmação)?
- **Q4:** Liga/desliga de dicas do mascote nas Configurações agora (recomendado: não)?
- **Q5:** ~~Encomendar a mão indicadora (A-1)?~~ Resolvida: a pata chegou em 08/12.

## 7. Arquivos previstos

- **Novos:** `levels/tutorial.json`, `scripts/ui/tutorial/tutorial_director.gd`, `scripts/ui/tutorial/how_to_play.gd`, `scripts/ui/mascot_hints.gd`, `tests/smoke_tutorial.gd` e testes de unidade em `tests/run_tests.gd`.
- **Alterados (com aviso ao orquestrador, porque são compartilhados):** `level_screen.gd` (ganchos pequenos), `help_panel.gd` (abas), `main_menu.gd` (gatilho do Jogar), `mascot.gd` (fim do timer de 10–14 s, balão fixo), `game.gd` (`start_tutorial`), `progress_manager.gd` (2 chaves aditivas), `localizer.gd` (chaves `tut_*`, `hint_*`, `help_tab_*`, `how_*`).
