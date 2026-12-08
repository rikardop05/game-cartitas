# Cartitas Infinity — Spec: Hero Cards e Coleção

> Spec de feature (complementa `docs/spec.md`). Termos em itálico são do glossário (`CONTEXT.md`). Status: **planejamento**, ainda não implementado.

## Problem Statement

Hoje, vencer um *Level* com 3 estrelas dá a mesma recompensa de vencer com 1 estrela: a placa de estrelas na tela de vitória e, só na primeira vitória, alguns *Powers*. Repetir um Level para melhorar o tempo não rende nada de concreto e o jogador não tem um objetivo de longo prazo além das 45★. Falta um momento de recompensa que valha o esforço do 3★.

## Solution

A primeira vez que o jogador fizer **3 estrelas** num Level da campanha, ele desbloqueia a *Hero Card* daquele Level: uma ilustração especial do *Hero* da fase, numa moldura de carta. Ela aparece numa **tela de revelação** que entra logo depois da tela de vitória (carta virada, brilho, giro, revelação) e fica guardada numa **Coleção** acessível pelo menu, com 15 espaços. É uma recompensa só visual e não altera o gameplay.

## User Stories

1. Como jogador, ao fazer 3★ num Level pela primeira vez, quero ver uma revelação animada da Hero Card daquele Level, para sentir que o esforço valeu a pena.
2. Como jogador, quero que a revelação mostre o nome do Hero e uma frase curta sobre ele, para conhecer os personagens.
3. Como jogador, quero poder pular a animação com um toque, para não perder tempo em replays.
4. Como jogador, quero ir direto da revelação para a Coleção ou continuar o fluxo normal da vitória.
5. Como jogador, quero abrir a Coleção pelo menu e ver os 15 espaços, com os conquistados em cores e os bloqueados como silhueta.
6. Como jogador, quero ver em cada espaço bloqueado qual Level e quantas estrelas faltam, para saber o que fazer.
7. Como jogador, quero tocar numa Hero Card conquistada e vê-la ampliada com nome e frase.
8. Como jogador que já tinha 3★ antes da atualização, quero receber as Hero Cards desses Levels sem precisar jogar de novo.
9. Como jogador, quero um selo "Novo" nas cartas que ainda não vi na Coleção, e um aviso no botão do menu enquanto houver alguma.
10. Como jogador, quero que repetir um Level onde já tenho 3★ não mostre a revelação de novo.

## Implementation Decisions

### Regra de concessão
- **Gatilho:** vitória de campanha com `stars == 3` num Level cuja Hero Card ainda não está na Coleção. A concessão acontece em `ProgressManager.record_victory` (mesmo lugar dos *Powers* de primeira vitória), que passa a devolver também a Hero Card recém-ganha, se houver.
- **Idempotente:** cada Hero Card é concedida uma única vez; replays com 3★ não mostram a revelação de novo.
- **Endless Mode:** não concede Hero Cards.
- **Uma Hero Card por Level**, com ID por Level (e não por Hero), porque o `wolf_knight` aparece no L9 e no L15. A carta do **L15 é uma cena final especial** (o wolf_knight com os outros heróis), diferente da do L9.

### Dados (data-driven)
- Campo novo e opcional `hero_card` no JSON de cada Level:
  ```json
  "hero_card": { "id": "l01_cat", "hero": "cat", "art": "card_l01_cat" }
  ```
  - `id`: chave estável no save. `hero`: id do roster (para nome/placeholder). `art`: arquivo em `assets/ui/hero_cards/<art>.png`.
  - Nome e frase vêm do Localizer: `hero_card_<id>_name`, `hero_card_<id>_lore` (pt/en).
  - `bg` (opcional): tema do fundo da carta, um de `forest`, `arcane`, `kingdom` (`LevelLoader.CARD_BACKGROUNDS`). Arquivo: `assets/ui/collection/backgrounds/card_bg_<bg>.png` (1024×1536, 2:3, opaco). **Default `""`** = sem fundo temático: a carta usa o painel pintado de paleta de antes. Exemplo:
    ```json
    "hero_card": { "id": "l01_cat", "hero": "cat", "art": "card_l01_cat", "bg": "forest" }
    ```
  - Validação (`LevelValidator`): `bg` vazio ou ausente é aceito; qualquer outro valor fora de `CARD_BACKGROUNDS` é erro (`hero_card.bg '<x>' is not one of [...]`). `LevelLoader.hero_card_of` devolve sempre a chave `bg` (string).
  - O fundo é escolhido por DADO da carta, nunca por número de Level (ADR-0001). Camadas na Coleção: fundo (cover dentro da abertura da moldura) → herói → moldura, na miniatura, na carta selecionada e no detalhe. Slots bloqueados ignoram `bg` (silhueta própria sobre painel escuro).
  - Mapeamento atual (tema do herói): **forest** = L1 cat, L2 wolf_ranger, L3 boar, L4 mouse, L6 frog, L11 duck; **arcane** (magos/místicos) = L5 owl, L12 cat_mage, L14 sacer; **kingdom** (cavaleiros/castelo/reino) = L7 knight, L8 bunny, L9 wolf_knight, L10 whale, L13 rhino, L15 finale. Para um herói novo, basta escolher o tema no JSON do Level.
- `LevelLoader`/`LevelConfig` leem o campo; `LevelValidator` exige que os IDs sejam únicos entre Levels e que o `hero` exista no roster.
- Um Level sem `hero_card` não concede carta e não ocupa espaço na Coleção. A Coleção é montada a partir dos Levels que têm o campo, nunca de uma lista fixa de 15.

### Persistência
- `ProgressManager` ganha `collection: Dictionary` → `{ "<card_id>": { "level": "<id>", "seen": bool } }`, serializado em `to_dict`/`from_dict` (a ausência do campo num save antigo vira `{}`).
- **Migração retroativa:** ao carregar o save, todo Level com `stars == 3` e `hero_card` definido, mas sem carta na Coleção, recebe a carta com `seen: false`. Essas cartas **não** disparam a tela de revelação; só ganham o selo "Novo".
- Ver a carta ampliada na Coleção (ou a revelação completa) marca `seen: true`.
- O "Resetar progresso" em Opções também limpa a Coleção.

### Tela de revelação (Hero Card Reveal)
- Overlay próprio, separado do `_show_victory_screen`, aberto pela `level_screen.gd` quando `Game.complete_level` informa uma carta nova. Ele entra depois que a placa de estrelas da vitória pousa (~0,8 s), por cima da composição de vitória.
- **Sequência (~2,5 s, tweens no código):** escurece o fundo → o verso da carta sobe do centro com brilho pulsante → gira em Y (escala X 1→0→1) revelando a face → raios/partículas douradas atrás (reaproveitar `scripts/ui/fx`) → título "Nova Hero Card!" e o nome do Hero entram → frase do Hero → botões.
- Tocar em qualquer lugar durante a animação pula direto para o estado final.
- **Botões:** "Continuar" (fecha o overlay e volta à tela de vitória com os botões normais) e "Ver coleção" (abre a Coleção destacando a carta nova; ao sair, volta para a lista de Levels).
- O Hero da fase aparece com a expressão `sequence` (feliz), se a composição tiver espaço; senão, fica de fora.
- Funciona em paisagem e retrato (Design Size 640×360 / 360×640) e precisa caber no `repro_hud_bounds`.
- SFX: usa um bipe/placeholder do `Audio` até haver som definitivo (fora de escopo).

### Tela de Coleção
- Cena nova (`scenes/collection.tscn` + `scripts/ui/collection_screen.gd`), aberta por um botão novo no menu principal. O botão mostra um ponto/selo enquanto houver carta com `seen: false`.
- **Grade:** 15 espaços na ordem dos Levels (paisagem 5×3, retrato 3×5, com rolagem se o tamanho mínimo de toque exigir). Contador "X/15" no topo.
- **Espaço conquistado:** miniatura da face com a moldura e selo "Novo" se `seen == false`.
- **Espaço bloqueado:** silhueta (a arte com `modulate` preto/escuro, ou o verso da carta se a arte ainda não existir), mais "Level N" e as estrelas atuais do Level (ex.: ★★☆). Um Level ainda bloqueado mostra só um cadeado.
- **Ampliar:** tocar numa carta conquistada abre a carta grande com nome e frase e marca `seen`.
- Voltar retorna ao menu (ou à lista de Levels se veio da revelação).

### Arte
- **Arte final:** 15 ilustrações novas, uma por Level, em `assets/ui/hero_cards/card_lNN_<hero>.png`, na proporção **2:3** (sugestão de 768×1152). A do L15 é a cena final especial. Também entram uma moldura (`hero_card_frame.png`), um verso (`hero_card_back.png`) e um selo "Novo". Isso vai para o `docs/ART-GUIDE-*.md` e para o `ASSET-AUDIT.md`.
- **Placeholder até a entrega:** quando `card_*.png` faltar, a carta usa o retrato atual `hero_<id>.png` sobre um fundo pintado com a moldura. A troca pela arte final acontece só pelo arquivo, sem mudar código (o mesmo padrão do `crystal`).
- Pipeline hi-res da UI (`UiHelpers.hires_texture`, mipmaps, filtro trilinear), como as cartas e o HUD.
- **Posicionamento do herói pela tinta (bbox de alpha):** a Coleção não usa o retângulo do PNG. `HeroCardArt.ink_rect` lê `data/hero_card_ink.json` (`{ "<res path da face>": [x, y, w, h] }`, normalizado 0..1, pixels com alpha ≥ 0.5). Cada herói é escalado para 90% da altura da abertura da moldura (limitado a 96% da largura), com o centro da tinta no centro da abertura e os pés a 3% da base (`HERO_HEIGHT`, `HERO_MAX_WIDTH`, `HERO_BOTTOM` em `collection_screen.gd`). Face ausente no JSON é medida em runtime (uma vez, com cache), então nada quebra; o JSON só evita o custo.
- **Quando re-rodar `tools/measure_hero_ink.gd`:** ao adicionar um herói ou level com `hero_card` novo, ao trocar um PNG de face (placeholder `hero_<id>.png` ou a arte final `card_lNN_<hero>.png`, que passa a valer em vez do retrato) ou ao mudar o limiar de alpha. Comando: `godot --headless --path . --script res://tools/measure_hero_ink.gd` (reescreve o JSON inteiro; commitar o resultado).
- **Peças geradas em `assets/ui/collection/generated/`** (a arte do pack fica intocada): `card_frame_{standard,selected}_open.png` (molduras com a abertura transparente, de `tools/make_collection_card_frames_open.gd`) e `card_frame_locked_border.png` + `card_lock.png` (borda e cadeado separados, de `tools/make_collection_locked_parts.gd`). Rodar a ferramenta e depois `godot --headless --path . --import` se o pack de molduras mudar.

### Localização
- Chaves novas (pt/en): `hero_card_new_title`, `hero_card_continue`, `hero_card_view_collection`, `collection_title`, `collection_count`, `collection_locked`, `collection_new`, `menu_collection`, e `hero_card_<id>_name` / `_lore` para os 15 IDs.

## Testing Decisions

- **Unit (`tests/test_hero_cards.gd`):** a carta é concedida só com 3★; não é concedida com 1★ nem com 2★; não é concedida de novo em replay; vencer com 2★ e depois 3★ concede na segunda vitória; a migração de save antigo concede com `seen:false` e não marca revelação; o reset limpa a Coleção; ida e volta por `to_dict`/`from_dict`; nada é concedido no Endless.
- **Validator:** os 15 Levels têm `hero_card` com ID único e `hero` válido.
- **Smoke (`tests/smoke_hero_card_reveal.gd`):** vitória 3★ abre o overlay; o toque pula para o estado final; "Continuar" volta à vitória; "Ver coleção" abre a Coleção.
- **Smoke (`tests/smoke_collection.gd`):** a grade mostra 15 espaços; estados conquistado/bloqueado/novo; ampliar marca `seen`.
- **`repro_hud_bounds`:** novas views da revelação e da Coleção, em paisagem e retrato, dentro do Design Size e com alvos de toque válidos.

## Out of Scope

- Hero Cards com efeito no gameplay (novos *Card Types*, buffs, Powers extras).
- Hero Cards no Endless Mode e conquistas por pontuação.
- Compartilhar a carta (imagem/rede social), animação quadro a quadro, SFX definitivo.
- Raridades, duplicatas, moedas e troca de cartas.

## Plano de implementação (fatias)

1. **Domínio + save:** campo `hero_card` em `LevelConfig`/`Loader`/`Validator`; `collection` no `ProgressManager` (concessão, migração, reset); `Game.complete_level` repassa a carta nova; testes unitários. *(Independente de UI.)*
2. **Dados + placeholders:** `hero_card` nos 15 JSONs, chaves do Localizer (nome/frase), fallback de arte com retrato + moldura.
3. **Tela de revelação:** overlay na `level_screen.gd` + smoke + bounds.
4. **Coleção + botão do menu:** cena, grade, ampliar, selo "Novo" + smoke + bounds.
5. **Docs/arte:** `CONTEXT.md` (glossário), `spec.md` (Progressão), `ART-GUIDE-*`, `ASSET-AUDIT`, `CHANGELOG`; pedido de arte das 15 ilustrações + moldura/verso.

As fatias 1 e 2 podem rodar em paralelo. A 3 e a 4 dependem da 1 e podem rodar em paralelo entre si.

## Questões em aberto

- Texto das 15 frases (lore) dos Heroes: quem escreve?
- A tela de revelação deve mostrar também o Hero da fase ao lado da carta, ou só a carta?
- Ícone do botão da Coleção no menu: arte nova no kit v2 ou ícone existente?
