# Cartitas Infinity — Spec: Board adaptado à tela (retrato jogável)

> Spec de feature (complementa `docs/spec.md` e o ADR-0001). Termos em itálico são do glossário (`CONTEXT.md`). Status: **implementado** (fatias 1–3; fatia 4 = docs). Resultado da fatia 1: 44 px garantidos até L8 no retrato 360×640 (envelope 316×335); L9–L15 ~33–37 px; paisagem 16:9 L15 = 30 px; todos os 15 Levels geram e são solucionáveis em 360×640, 360×800 e 640×360 (≤ 542 ms). O empilhamento denso foi tentado e ficou **experimental e desligado** (`BoardEnvelope.DENSE_ENABLED = false`): não levou L9–L15 a 44 px e quebrou a geração de alguns boards. Tabela completa em `docs/LEVEL-CONFIG-SCHEMA.md`.

## Problem Statement

No celular em retrato, só os *Levels* iniciais são jogáveis. O *Board* é sempre gerado **largo** (base com proporção mínima de 1,15:1, e de 1,5 a 1,6:1 a partir do L3; até 14×7 cartas no L15). O próprio envelope "retrato" do código (`LevelConfig.PORTRAIT_BOARD_ENVELOPE = 336×177`) é largo. Numa tela em pé, um Board de 14 colunas cabe com cartas de **~24 px de design** e sobra uma faixa vazia grande embaixo dele (print do usuário, L15). Em telas de resolução menor, ou numa janela pequena no desktop, essas cartas ficam impossíveis de tocar.

No paisagem 16:9 o jogo está bom, mas o Board também não aproveita todo o espaço quando a proporção da tela foge de 16:9.

## Solution

A geometria do Board passa a ser escolhida **na hora de começar o Level**, a partir do **espaço real** que o Board tem na tela, e não mais de uma constante:

- **Retrato:** Board **alto e mais profundo**. Base com menos colunas e mais linhas, e mais *layers* quando for preciso para caber as mesmas cartas. Carta com no mínimo **44 px de design**.
- **Paisagem:** continua largo, mas também é medido pelo espaço real. Telas 4:3, 21:9 e janelas fora do padrão aproveitam a área.
- **Mesmas cartas, mesmo objetivo:** mesmos *Card Types* e quantidades, mesmos *Support Decks*, mesmos tempos de estrelas. O gerador mira a mesma proporção de cartas livres no início (`free_ratio`), para a dificuldade continuar comparável.
- **Orientação travada durante o Level:** no celular, a orientação fica fixa enquanto o Level dura.
- **Reserve recolhida no retrato:** a barra de pedra da *Reserve* vira uma aba fina, e o espaço vai para o Board. A *Clearing Zone* continua sempre visível, em 2 linhas (4+3) com cartas grandes, como na referência.

## User Stories

1. Como jogador no celular em retrato, quero cartas grandes o bastante para tocar com o dedo em todos os 15 Levels.
2. Como jogador num celular de tela pequena ou de baixa resolução, quero que o Board se ajuste ao espaço da minha tela, e não a uma tela padrão.
3. Como jogador num celular comprido (20:9), quero que o Board use a altura a mais, com menos camadas e cartas maiores.
4. Como jogador, quero que o mesmo Level seja tão difícil em retrato quanto em paisagem: mesmas cartas e mesmos tempos de estrela.
5. Como jogador, quero que girar o celular no meio de um Level não bagunce o Board.
6. Como jogador em retrato, quero a Reserve recolhida numa aba no rodapé, que abre ao tocar e abre sozinha quando o *Hold* manda cartas para ela.
7. Como jogador, quero ver quantas cartas há na Reserve mesmo com ela recolhida.
8. Como jogador no desktop em paisagem, quero que nada piore no layout atual e que o Board use o espaço a mais se a janela não for 16:9.

## Implementation Decisions

### 1. Envelope do Board medido, não constante
- `LevelLayout.compute(viewport)` já calcula o retângulo `board_inner`. Esse retângulo vira a fonte da verdade: no início do Level, `LevelScreen` passa o **envelope real**, em px de design, para o carregamento do Level (`Game`/`LevelLoader`, até `LevelBoardGenerator`).
- Novo objeto de valor **`BoardEnvelope`**, com o tamanho em px de design, a orientação e a carta mínima. Ele substitui o uso de `PORTRAIT_BOARD_ENVELOPE` e `LANDSCAPE_BOARD_ENVELOPE` na geração. As constantes ficam só como **envelopes canônicos de validação**: retrato 360×640 e paisagem 640×360, recalculados a partir do `LevelLayout`.
- Isso segue o ADR-0001: a expansão estrutural vem de um perfil/capability explícito (o `BoardEnvelope`), **nunca** de uma condição por número de Level.

### 2. Geometria derivada do envelope
Para cada linha de `DifficultyProfile`, a geometria da base deixa de ser fixa (`columns × rows`, `aspect_min`) e é **derivada** de `board_cards`, `free_ratio` e do envelope:
- **Carta-alvo:** a maior carta, até `MAX_BOARD_CARD_PX = 60`, que permita encaixar `board_cards` com o menor número de *layers* possível, sem passar do teto de layers.
- **Carta mínima:** 44 px de design no retrato. No paisagem, manter o mínimo atual ou subir até onde o espaço permitir; validar com a captura.
- **Base:** `columns = floor(env.w / carta)` e `rows = floor(env.h / carta)`. `aspect_target`, `aspect_min` e `aspect_max` são derivados da proporção do envelope e não ficam mais fixos em 1,6 / 1,15–2,25. O retrato passa a aceitar base **mais alta do que larga**.
- **Layers e `layer_ratio`:** se a base não comportar as cartas com os layers da linha, sobem os layers (até `MAX_LAYERS`, que pode subir para 6) e o `layer_ratio` (até ~0,85). Hoje cada layer superior é posicionado num reticulado de **quarto de carta**, apoiado em pelo menos 2 cartas e escondendo no máximo 75% de cada uma (`BoardPipeline`). Cabem cerca de `(colunas−1) × linhas` cartas por layer superior, então pilhas profundas são viáveis.
- **Exemplo de viabilidade (L15, 171 cartas, retrato 360×640 com a Reserve recolhida):** o Board útil fica em torno de 320×300 de design. Com carta de 44, a base é 7×6 = 42 cartas; mais 4 layers de ~32 dão ~170. São **5 layers**, com cerca de 20% de cartas livres no início, o que bate com o `free_ratio` 0,21 do L15. Num celular 20:9 (360×800) a base chega a 7×9 e precisa de menos layers.
- **Gate de dificuldade:** o pipeline já rejeita tentativas fora de `free_ratio_min` e `free_ratio_max`, e esses limites continuam valendo. A garantia de solvabilidade (`SolvabilityChecker`, com Decks e *Powers*) não muda.
- **Determinismo:** a seed passa a ser derivada de `(seed da linha, assinatura do envelope)`, com o envelope arredondado em degraus de carta inteira para não gerar boards diferentes por 1 px. Mesmo aparelho, mesma orientação, mesmo Board. Testes e `LevelLoader.deterministic` usam os envelopes canônicos.

### 3. Orientação travada durante o Level
- No celular, ao entrar num Level, a orientação atual fica travada (`screen_set_orientation` com `SCREEN_PORTRAIT`/`SCREEN_LANDSCAPE`, sem sensor). Ao sair do Level, ela volta para a configuração do usuário.
- O botão de orientação dentro do Level (`level_screen.gd`, `_on_settings_orientation`) passa a **reiniciar o Level** na outra orientação depois de um aviso ("O Level vai recomeçar"). Hoje ele só reconstrói a tela, o que daria um Board com geometria errada.
- **Desktop:** redimensionar a janela no meio do Level não regera o Board. O Board atual só é reescalado, como hoje.
- `LevelSnapshot` (retry, Endless, salvar no meio do Level) guarda a geometria já gerada. Restaurar não regera o Board.

### 4. Layout de retrato (`LevelLayout._portrait`)
- **Reserve recolhida:** uma aba de ~16–20 px de altura no rodapé, com ícone e contador de cartas.
  - Tocar abre a Reserve deslizando para cima, sobreposta à Clearing Zone, com a altura atual de 48 px. Tocar fora ou na aba fecha de novo.
  - Quando o *Hold* manda cartas para a Reserve, ela abre sozinha por ~1,5 s e fecha. Se a Reserve estiver vazia, a aba fica discreta.
- Os ~30–40 px ganhos vão para o **Board**, que passa a ir do header até logo acima da faixa dos Decks e Powers. O relógio sobe para o header, como na referência (relógio e estrelas no topo).
- **Clearing Zone:** mantém 2 linhas (4+3). A carta da zona continua `min(58, (w−48)/4)`.
- **Hero no retrato:** hoje ele fica sobre a borda esquerda do Board. Ele não pode tirar área nem tocar nas cartas: fica atrás das cartas (já é `HERO_Z`) e, no retrato, menor ou só na faixa dos Decks. A posição final será validada na captura.
- Todos os alvos de toque continuam passando no `repro_hud_bounds`, incluindo a aba da Reserve com pelo menos 44 px de largura.

### 5. Paisagem
- O layout de 16:9 não muda visualmente.
- O Board usa o envelope medido (passo 1), o que ganha espaço em 4:3, 16:10 e 21:9 e em janelas soltas.
- Reserve recolhida no paisagem: **não** (fora de escopo, porque lá não falta altura).

### 6. Endless Mode
- Usa o mesmo caminho: o envelope da tela no início de cada *Round*.

## Testing Decisions

- **Unitários (`run_tests.gd`):**
  - `BoardEnvelope` → geometria: carta ≥ 44 no retrato canônico, para cada linha 1–15.
  - Número de cartas e tipos idênticos entre retrato e paisagem.
  - `free_ratio` dentro de `[min, max]`.
  - Seed estável por envelope.
- **Varredura de geração:** script novo no estilo do `probe_generation` que gera os 15 Levels em 4 envelopes: retrato 360×640, retrato 360×800, paisagem 640×360 e paisagem 4:3. Ele registra layers, carta, `free_ratio`, solvabilidade e **tempo de geração**, que é o maior risco num celular fraco. O CI roda a versão rápida.
- **Smokes:**
  - Abrir L1, L8 e L15 em retrato e em paisagem.
  - Abrir e fechar a Reserve.
  - Hold abrindo a Reserve sozinha.
  - Botão de orientação dentro do Level reiniciando o Level.
  - Snapshot e restore mantendo a geometria.
- **`repro_hud_bounds`:** novas vistas de retrato 360×640 e 360×800 com a Reserve aberta e fechada.
- **Capturas** em `docs/visual-reference/portrait_board/`: L1, L8 e L15 em retrato (16:9 e 20:9) e em paisagem, antes e depois.

## Out of Scope

- Mudar a quantidade de cartas por orientação (decidido: mesmas cartas).
- Tempos de estrela por orientação.
- Reserve recolhida no paisagem.
- Zoom ou rolagem do Board.
- Arte nova para a aba da Reserve. No começo ela é desenhada em código com o kit atual, e o pedido entra na lista de artes.

## Plano em fatias

1. **Domínio — envelope e geometria derivada:** `BoardEnvelope`; derivação de base, layers e `layer_ratio` em `LevelConfig`/`DifficultyProfile`; seed por envelope; validação canônica; testes unitários; varredura de geração (`probe_portrait_envelopes.gd`), com tempos.
2. **Fluxo do Level:** passar o envelope de `LevelScreen` para o loader; orientação travada; botão de orientação reinicia o Level; geometria guardada no snapshot; Endless.
3. **Layout de retrato:** Reserve recolhível (aba, abrir e fechar, abrir sozinha no Hold); Board maior; relógio no header; Hero sem tirar área do Board; `repro_hud_bounds`; capturas.
4. **Paisagem e polimento:** envelope medido no paisagem; conferir 4:3 e 21:9; atualizar docs (ADR-0001, `LEVEL-CONFIG-SCHEMA`, `CHANGELOG`, `CONTEXT.md` com o termo **Board Envelope**).

As fatias 1 e 3 podem andar em paralelo. A 2 depende da interface da 1, e a 4 vem por último.

## Open Questions

- **Tempo de geração no celular:** boards com 5–6 layers e 171 cartas podem demorar mais no pipeline e no `SolvabilityChecker`. Se passar de ~1 s num aparelho fraco, as alternativas são pré-gerar e salvar em cache por assinatura de envelope, ou gerar durante a tela de loading.
- **Teto de layers:** a fatia 1 confirma com a varredura se `MAX_LAYERS` sobe para 6.
