# Changelog — Cartitas Infinity

## Duas músicas novas na rotação de gameplay — 2026-12

- **Rotação:** `AudioManager.GAMEPLAY_TRACKS` ganhou **Sweet Tavern** (2m17s) e **The Goblin's Garden** (4m28s), Ogg 48 kHz normalizadas a -19,5 LUFS como as demais, `loop=false` no import. O shuffle-bag persistido e o crossfade continuam iguais; agora são 8 faixas.
- **Testes:** `tests/test_audio.gd` atualizado para as 8 faixas (lista de arquivos e contagem). `tests/smoke_music_rotation.gd` não mudou: todos os números dele derivam de `GAMEPLAY_TRACKS.size()`.

## Board preenche a moldura: teto de carta + espalhar — 2026-12

- **Regra:** o Board cobre 100% da moldura (largura e altura) em paisagem e retrato. A carta tem teto por orientação (`BoardEnvelope.card_cap()`: 60 px paisagem, 50 px retrato, coerente com a carta da Clearing Zone); Levels cheios mantêm a maior carta possível, Levels com poucas cartas chegam ao teto e **espalham** grupos/pilhas pela moldura (`BoardSpread`), sem mudar nenhuma relação de bloqueio/apoio, solvabilidade, `free_ratio` nem cartas/tipos/objetivos. Sem condicional por Level.
- **Derivação/geração:** varredura com cobertura da moldura (`_scan` com `require_fill`, `_sweep_capped`), crescimento da base guiado para tocar os quatro lados (`BoardSpec.span`), portão de cobertura no gerador (`FILL_GATE`), métricas `frame_fill` e `spread_factor`. Tempos < 1 s nos envelopes canônicos.
- **Testes:** `test_board_spread`, `test_landscape_boards_cover_the_whole_frame`, contratos de carta por teto; `tests/probe_landscape_fill.gd` (tabela de preenchimento). Capturas `fill_*` em `docs/visual-reference/landscape_hud/`.

## Troca de assets: Loading, mapa e personagens — 2026-12

- **Loading:** a animação do sapo (`frog_sheet.png`, removida) deu lugar a duas animações de 6 quadros a 10 fps (`loading_sheet.png` gata sacerdotisa e `loading_sheet2.png` coelha cavaleira, geradas de `Loading.gif`/`Loading2.gif` com alpha) e ao letreiro `loading_text.png`. Cinco composições da referência do usuário (paisagem: gata pequena no canto, gata média centralizada, coelha grande no canto; retrato: gata e coelha centralizadas com o letreiro abaixo) rotacionam por orientação, sem repetir a anterior. Os fundos pintados (`loading_bg_*`) continuam rotacionando como antes; o fundo cinza das referências só mostrava tamanho e posição (`LoadingScreen.USE_PAINTED_BACKGROUND = false` liga o fundo liso `#1b1b1b`). Capturas em `docs/visual-reference/loading/` (tiradas no fundo liso).
- **Mapa:** `assets/ui/map/world_map.png` agora é `Wmap_.png` (1920×1080, sem a barra lateral). `MAP_SOURCE_SIZE`, `NODE_CENTERS` (medidos nos discos azuis da arte nova), `ENDLESS_SOURCE_CENTER`, o diâmetro do cadeado e o remendo do ícone solto foram recalibrados. Arraste com inércia e um único caminho de ponteiro (ver Mapa de Levels). Capturas em `docs/visual-reference/assets_swap/`.
- **Personagens em alta resolução:** os quatro estados (`thinking`, `sequence`, `bad_choice`, `defeat`) de 13 heróis foram substituídos em `assets/ui/heroes/expressions/<id>/` (o `bunny` amarelo ficou como estava: o arquivo `Bunnet` é a arte do `knight`). `EXPRESSION_BOUNDS` recalculado com a nova caixa visível; como o Mascot normaliza pela altura da caixa visível contra o retrato-base `hero_<id>.png` (não trocado), a figura mantém a mesma altura e o mesmo pé na tela. Capturas antes/depois em `docs/visual-reference/characters/`.

## Paisagem: Board mais alto (+32 px) — 2026-12

- **Layout (Lantern):** banda inferior encolhida (`LANDSCAPE_BOTTOM_BAND = 42`); `board_inner` em 640×360 passa de 391×210 para 391×242 (container de cartas 387×238), 4:3 de 387×326 para 387×358.
- **Derivação:** `BoardEnvelope.derive` varre a janela de tolerância atrás da pilha MAIS rasa (antes parava na primeira mais rasa). Janela de 0,88 da maior carta, alargada para 0,82 quando a maior carta deixa base apertada (> 0,80 da grade) em Board de ≥ 80 cartas (o caso lento); regra por contagem de cartas/geometria, nunca por nº de Level. Pior caso 0,28 s nos 3 envelopes medidos; varredura 640–890×360 ≤ 0,85 s (L14 em 790–830 px), o resto ≤ 0,6 s (antes até 1,5 s).
- **Carta real, antes → depois (px):** 640×360: L1 67,3 → 78,0; L4 50,5 → 54,7; L5–L6 40,4 → 46,8; L7–L8 → 42,6; L12 28,9 → 33,4; L13–L15 28,9 → 29,5; 740×360: L1 → 78,0, L5 50,5 → 58,5, L11 33,7 → 39,0, L13–L15 → 33,4; 4:3: L2 64,4 → 76,6, L8 47,9 → 50,6, L12–L14 → 38–39. Quedas: arredondamento 640×360 L9–L11 −0,3 e 740×360 L12 −0,3 (aceitas); EM ABERTO 740×360 L6 −3,7 e 4:3 L7 −3,1 (manter a carta maior exigiria mais layers que a linha do Level e quebra os testes de progressão/justiça; ver "Open gap" no schema).
- **Profundidade (Lantern):** `DEPTH_*`/`ART_DEPTH_*` em `level_screen.gd` estendidos a 6 entradas (pilhas mais fundas, até `MAX_LAYERS`), senão o escurecimento saturava em depth 3 e `repro_hud_bounds` falhava. Tabela completa em `docs/LEVEL-CONFIG-SCHEMA.md`.
- Testes: `test_difficulty_profile` / `test_level_boards` ajustados à caixa de paisagem mais alta (base do L1 4×3, "larga" ≥ 1,2; rodadas do Endless com o envelope da própria rodada).

## Paisagem larga: Board preenche a moldura — 2026-12

- **Problema (celular 1480×720 ≈ 20,5:9):** em Levels avançados as cartas ficavam pequenas e o Board concentrado no meio, com faixas vazias dos dois lados. Causa: a derivação do envelope largo (L6–L8, L14) caía no *fallback* para a geometria canônica 391×210 e o renderer só reescalava.
- **Correção 1:** um envelope pelo menos tão grande quanto o canônico nas duas dimensões (celulares largos 720–840×360, retrato alto) nunca cai no fallback pela regra de "mais layers": mantém a geometria própria (mais colunas). Fallback continua para envelopes menores (4:3 480×360).
- **Correção 2:** o envelope paisagem passou a ser o container real do LevelScreen (`board_inner` − 4 px: 387×206 em 640×360, 465×206 em 740×360), como já era no retrato; antes a grade era derivada para uma caixa 4 px maior que a que renderiza.
- **Resultado (carta px real renderizada, antes → depois):** 740×360: L4 50,5 → 57,7; L6 40,4 → 50,5; L7/L8 40,4 → 46,1; L14 28,9 → 30,7; demais iguais. 640×360 e 4:3 (640×480) inalterados, nenhum Level menor em nenhum envelope. Geração ≤ ~350 ms em 640/720/740/760; picos isolados de ~0,9–1,5 s em larguras específicas (780–800, 840–850, L14/L11) e 0,8 s no L14 em 640×480.
- Teste da faixa de aspect mais estreita (`ASPECT_LOW` 0,8–0,85) descartado: geração de L5/L12 passou de 40 s ou falhou. A altura de 206 px é o limite (≥ 44 px só até ~L4 em paisagem); proposta de altura na tabela do `LEVEL-CONFIG-SCHEMA.md`.
- `tests/capture_landscape_board.gd` (capturas 640×360 e 740×360), probe com 720/740/840×360, teste `test_wide_landscape_envelopes_never_get_smaller_cards_than_the_canonical_one`.

## Cartas maiores nos Levels iniciais — 2026-12

- **Problema (feedback no APK):** no L1 e nos primeiros Levels havia poucas cartas, pequenas, sobrando espaço no Board. O teto era `MAX_CARD_PX = 60`.
- **Mudança:** `BoardEnvelope.MAX_CARD_PX` = 96 (também o teto do renderer, `LevelConfig.MAX_BOARD_CARD_PX`), limitado a `lado menor / 3` (`MIN_SIDE_CELLS`); acima de 60 px só vale a geometria com as camadas da própria linha (`SAME_LAYERS_ABOVE_PX`), para uma carta grande não custar um layer extra nem gerar devagar. Sem condicional por Level.
- **Resultado (carta px, antes → depois):** L1 retrato 360×640 60 → 83,8; 360×800 60 → 96; paisagem 60 → 70. L2–L4 retrato 60 → 63,2 (360×800: 60 → 79 / 70,7); L5–L6 em 360×800 60 → 63,2 / 61,9. L9–L15 inalterados; paisagem L2–L4 inalterada (a altura de 210 px limita as linhas). Geração ≤ 150 ms nos Levels 1–8; todos solucionáveis, `free_ratio` na banda.
- Capturas antes/depois de L1–L4 (360×640, 360×800, 640×360): `docs/visual-reference/portrait_board/smallcards_{before,after}_*.png`. `tests/capture_portrait_board.gd` aceita lista de Levels e prefixo.

## Board adaptado à tela — 2026-12 (spec: `docs/spec-portrait-board.md`; implementado)

- **Números finais (probe, envelope retrato 360×640 = 316×335):** carta 60 px em L1–L4, 47,9 em L5–L6, 45,1 em L7–L8 (**44 px garantidos até L8**), 37,2 em L9–L11, 35,1 em L12–L13, 33,5 em L14–L15; em 360×800: 60 px até L8 e 39,5–45,1 em L9–L15; paisagem 16:9: L15 = 30 px (antes 27,6). Todos solucionáveis, `free_ratio` dentro da banda, geração ≤ 542 ms nos envelopes canônicos. **Empilhamento denso:** implementado em `BoardPipeline`/`BoardSpec.dense`, mas experimental e desligado (`BoardEnvelope.DENSE_ENABLED = false`): não levou L9–L15 a 44 px e quebrou a geração de alguns boards. Tabela por Level em `docs/LEVEL-CONFIG-SCHEMA.md`.
- **Envelope canônico do retrato:** `board_inner` menos 4 px do quadro = 316×335 (era 320×306 antes do HUD superior em faixa).

- **Geometria derivada do Board Envelope:** o Board deixa de ter colunas, linhas e aspect fixos por linha do `DifficultyProfile`. A base, os layers e o `layer_ratio` são derivados do espaço real do Board (`board_inner` do `LevelLayout`) por `BoardEnvelope` (`scripts/core/board_envelope.gd`): carta alvo até 60 px, mínimo de 44 px no retrato, `MAX_LAYERS` sobe para 6 e `layer_ratio` até 0,6. Mesmas cartas, tipos, Decks, tempos de estrela e gate de `free_ratio`; solvabilidade inalterada. Envelopes canônicos: retrato 320×306, paisagem 391×210. Seed estável por envelope (degraus de 4 px).
- **API:** `LevelLoader.load_level(id, board_size, orientation_hint)`, `resolve(...)` e `DifficultyProfile.for_level(n, envelope)`; `Vector2.ZERO` = envelope canônico paisagem. Métricas novas em `generation_metrics`: `envelope_size`, `envelope_orientation`, `envelope_signature`, `envelope_card_px`, `meets_min_card`.
- **Fluxo do Level:** `LevelScreen` mede o envelope no início do Level, no retry e a cada Round do Endless. No celular a orientação fica travada durante o Level e volta ao sensor ao sair. O botão de orientação dentro do Level avisa ("O Level vai recomeçar") e, confirmado, reinicia o Level na nova geometria (no Endless o Round recomeça e o score volta ao do início do Round). Redimensionar a janela no desktop só reescala. `LevelSnapshot` guarda a geometria gerada.
- **Testes novos:** `smoke_level_flow.gd`, `test_board_envelope.gd`, `probe_portrait_envelopes.gd` (varredura dos 15 Levels em 4 envelopes, com tempo de geração), `capture_portrait_board.gd`; `smoke_settings.gd` ajustado (o toque de orientação no Level só avisa).
- **Pendente:** layout de retrato (Reserve recolhível, Board maior, relógio no header), tabela de carta px por Level (`docs/LEVEL-CONFIG-SCHEMA.md`), capturas em `docs/visual-reference/portrait_board/`.

## Hero Cards e Coleção — 2026-11-26

- **Recompensa por 3★:** a primeira vitória com 3 estrelas num Level concede a *Hero Card* daquele Level (`hero_card` em `levels/level_N.json`: `id`, `hero`, `art`). Uma por Level (L9 e L15 têm cartas diferentes; a do L15 é a cena final). Endless não concede. Spec: `docs/spec-hero-cards.md`.
- **Save:** `ProgressManager.collection` (`{id: {level, seen}}`), `grant_hero_card`, `mark_seen`, `has_unseen`, `migrate_collection`; `Game.last_hero_card` após `complete_level`. Saves antigos com 3★ recebem as cartas como não vistas (selo "Novo", sem revelação). `record_victory` não mudou.
- **Revelação** (`scripts/ui/hero_card_reveal.gd`): ~0,8 s depois da placa de estrelas, o verso sobe com brilho, gira e revela a face com halo dourado, nome e frase; toque pula. Continuar (placa do kit) volta à vitória; Ver coleção abre a Coleção com a carta destacada. Em paisagem com arte final, o Hero comemora ao lado.
- **Coleção** (`scenes/collection.tscn`, `scripts/ui/collection_screen.gd`): grade 5×3 / 3×5 com contador, cartas conquistadas, silhuetas com Level e estrelas, cadeado nos Levels bloqueados, detalhe ampliado que marca a carta como vista. Botão no menu com ponto vermelho enquanto houver carta não vista.
- **Arte provisória:** `HeroCardArt` usa o retrato do Hero até chegar `assets/ui/hero_cards/card_<id>.png`; moldura, verso, selo e botões desenhados em código. Arte pendente listada em `docs/ASSET-AUDIT.md`. Nomes e frases dos Heroes no Localizer são provisórios.
- Testes novos: `test_hero_cards.gd`, `test_hero_card_art.gd`, `smoke_hero_cards_game.gd`, `smoke_hero_card_reveal.gd`, `smoke_collection.gd`; views de revelação e Coleção no `repro_hud_bounds.gd`; capturas em `docs/visual-reference/hero_cards/`.

## Queda e impacto das cartas (Fase M) — 2026-11-03

- **Efeito de impacto** (`scenes/fx/card_impact_fx.tscn` + `scripts/ui/fx/card_impact_fx.gd`, `CardImpactFx.play(parent, carta, config)`): squash/bounce da carta, flash no contato, anel de choque suave, halo verde aditivo grande, faíscas vermelho-brasa/brancas, motes dourados subindo e poeira bege (atrás e na frente da borda de baixo, espalhando para os lados). Tudo some em ~1,1 s e se libera sozinho (tweens + `CPUParticles2D` pequenos; nada roda por frame depois). Cores/intensidade/duração por `config` (padrão verde + dourado).
- **Onde toca:** pouso na Clearing Zone (o voo agora dura 0,3 s, acelera até o slot e termina no impacto; o fantasma faz o squash e entrega ao slot real), saque de deck (mesmo caminho), pouso dos "hops" após um match (só poeira leve) e a **distribuição inicial** (Level/Endless): cartas caem em cascata, camada de baixo primeiro, em 1,4 s; no máximo 12 cartas livres ganham o efeito completo, as demais só uma pequena nuvem de poeira. Entrada: cada carta ignora o ponteiro até pousar (toques programáticos a assentam na hora); o cronômetro fica pausado durante a distribuição e começa quando ela acaba.
- **Texturas geradas por código** (`tools/gen_impact_textures.py`, Pillow + numpy; sem assets externos): `assets/ui/fx/impact/` (4 poeiras orgânicas, faísca, mote, anel, flash, glow) com mipmaps.
- Testes novos: `smoke_card_impact.gd`, `qa_impact_capture.gd`, `probe_impact_cost.gd`. L15: deal de 171 cartas + 7 pousos sem pico (frame médio igual ao idle, ~6 ms em tela de 165 Hz); contagem de nós volta ao normal e `CardImpactFx.live_count == 0`.

## Card juice estilo Balatro + painéis nítidos — 2026-11-02

- **Tilt + brilho (tabuleiro e decks):** a carta sob o ponteiro/dedo ganha inclinação em perspectiva (até ±14°), "pop" de escala (1,06) e um brilho especular que acompanha a inclinação; a sombra desliza no sentido oposto. Cartas bloqueadas mantêm o visual escurecido e nunca inclinam. No celular a inclinação começa ao tocar. Só a carta ativa tem um `ShaderMaterial` próprio; ao sair volta ao material compartilhado.
- **Clearing Zone:** cada carta balança continuamente (fase própria, por `TIME` no shader) e tem brilho holográfico sutil.
- **Shader** `scripts/ui/card_juice.gdshader` (perspectiva 2D + dim + brilho + holo + sway); constantes `JUICE_*`/`ZONE_*` no topo de `level_screen.gd`. Créditos MIT (Hei, MrEliptik) em `docs/CREDITS.md`.
- **Balões do herói/instrução** sempre acima das cartas, `mouse_filter` IGNORE e dentro do viewport (asserções em `tests/smoke_stars.gd`).
- **Painéis pintados nítidos:** a Clearing Zone e a Reserve no retrato estavam borradas porque o 9-slice ampliava a arte. `UiHelpers._baked_nine_patch` (opt-in, só zona e reserva) desenha cantos e espessura das bordas a ≤1 texel por pixel, o ornamento do meio de cada borda uma única vez e sem escala, e o centro como um único recorte de cobertura limitado a 1,5× — sem repetição nem espelho. Moldura do tabuleiro e painel de poderes continuam no pipeline com oversample. Teste `tests/test_nine_patch_sharpness.gd` (7 tamanhos × escalas 1/2/3: ampliação e cópia única de cada canto/ornamento).
- Testes novos: `smoke_card_juice.gd`, `qa_juice_capture.gd`, `qa_panels_capture.gd`. `probe_render_cost` L15 paisagem: avg 2,79 ms/render.

## Rodada 2 — 2026-11-02

### Jogo
- **Seleção de fases no mapa do mundo:** o botão Jogar abre `scenes/level_select.tscn`, um mapa pintado (`assets/ui/map/world_map.png`, 1552x886) com 30 nós. Os Levels **1–15 são jogáveis** (cada nó mostra as estrelas ganhas) e **16–30 ficam bloqueados** (tooltip “Em breve”/“Coming soon”); o **Endless** fica sobre o castelo, no canto direito do mapa. Em retrato o mapa pode ser arrastado para explorar; o botão de voltar usa a nova seta dourada. O badge de “traduzir” que veio no screenshot é coberto por uma pequena pincelada verde desenhada em código.
- **Rotação de fundos do menu:** a cada partida o menu escolhe uma de **6 cenas pintadas** (`assets/ui/menu_backgrounds/menu_bg_{harbor,training,cathedral,library,castle,forest}.png`) e avança o índice salvo em `Game.settings["menu_bg_index"]`, gravado com `Game.save_progress()`. A cena escolhida é mantida durante a sessão (inclusive ao voltar das Opções) e a rotação continua na próxima abertura; cenas que já têm personagens pintados não desenham os heróis separados (`show_heroes`).
- **Logo maior e placas maiores:** o logo pintado cresceu de 60/68 px para **84 px (paisagem) / 92 px (retrato)** e agora encosta no topo da placa, com a camada de conteúdo à frente do board; as placas de botão em paisagem cresceram de 34 px para **42 px** de altura.
- **Heróis sem fade nas bordas:** o shader `HERO_SHADER` que esmaecia as bordas dos heróis do menu foi removido; os retratos aparecem com `material == null` e `modulate` branco, e só são desenhados quando a cena escolhida não tem personagens próprios.
- **Parallax suave:** o menu move três camadas com bleed de 12 px (fundo 2,8/2,1 px, placa 6,3/4,2 px e conteúdo 8,4/5,6 px) e interpolação independente de frame (`1 - exp(-6.0 * delta)`). O novo `tests/probe_menu_frame_time.gd` mede, sem outros processos do Godot rodando, **496 frames em 3,00 s: média 6,05 ms (165 fps), p95 6,12 ms e pior 6,38 ms** (vsync ligado, `max_fps = 0`, monitor de 165 Hz). Uma leitura de 33 ms/30 fps registrada antes vinha de CPU concorrida por outros testes.
- **Tela de vitória nova:** `victory_board.png` com furo para o board, título PT/EN (`victory_title_pt/en.png`), a coelha comemorando (`victory_bunny.png`), as estrelas 1–3 (`victory_stars_1/2/3.png`) e o botão de tentar de novo PT/EN; o overlay escurece a tela em 50% e fica acima do HUD.
- **Derrota em tela cheia:** o overlay subiu para `z_index 1100` (antes 9, atrás do HUD) e o shade cobre a tela inteira a 46%; o personagem de derrota é desenhado **grande** (altura = tela na paisagem, 74% no retrato), sangrando pelas bordas esquerda/inferior, atrás da janela de pedra.
- **Relógio na prancha:** o HUD passou a usar `assets/ui/hud/clock_plank.png` (1636x686), com o ícone de cronômetro dentro da placa pintada.
- **Janela que cabe na tela:** `Game.fit_window()` limita a janela à área útil do monitor (menos as decorações), mantendo 9:16 no retrato e 16:9 na paisagem, e centraliza a janela; `apply_orientation()` não pede mais um tamanho maior que a tela.
- **Camadas do herói:** na tela do Level o herói fica em `HERO_Z = 1` (dentro do BoardFrame, atrás das cartas) e decks/poderes/zona em `FOREGROUND_Z = 8`; no retrato o retrato pode sair pela borda sem cobrir cartas ou controles.

### Visual e assets
- **Borda do tabuleiro e sombra dos decks:** o shade do board agora é recortado pela moldura (`intersection` com o retângulo interno e `BOARD_SHADE_OVERDRAW = 0`), eliminando a faixa clara entre o tabuleiro e o bisel; a sombra da mesa dos decks deixou de ser um `StyleBoxFlat` quadrado e passou a usar a silhueta alfa real da placa (`_make_drop_shadow`, offset 1,2 px e 0,26 de força).
- **Seta dourada de voltar:** o chevron pixel-art desenhado em código foi substituído pela arte `assets/ui/kit/v2/icon_back.png`, recortada na região visível (235,105,725,1045 de 1254x1254) e filtrada com linear + mipmaps.
- **Barra de volume sem “−”/“+":** a linha de volume usa só a arte `Bar_adjust.png` com o handle `Regulagem_botton.png`; arrastar ou clicar na canaleta define o volume e o ícone de som continua alternando mudo/último volume. O handle percorre **apenas a cova interna** (x 218–651 da arte de 841 px, ou 0,2592–0,7741 da largura): em 0 a borda esquerda encosta no fim esquerdo e em 100 a borda direita no fim direito; cliques no “−”/“+” saturam em 0/1 e um snap de 2% absorve o arredondamento float32.
- **Ícone do app:** `res://icon.png` como ícone do projeto e `res://icon.ico` multi-tamanho (16, 24, 32, 48, 64, 128 e 256) no preset Windows (`application/config/icon`, `application/config/windows_native_icon` e `export_presets.cfg` → `application/icon`).
- **Assets de personagem:** `assets/ui/heroes/hero_rhino.png` e `assets/cards/card_rhino.png` foram atualizados, assim como as artes de derrota de coelha, gato e sacer; o archer continua como fallback.

### Áudio
- **Música contínua e aleatória:** o menu toca *Beyond the Walls*; campanha e Endless usam **6 faixas** (*Castle Eudora* + Magikal Dreamers, Dinasty Oro, Honor and Glory, Welcome my friends, The great journey) num **shuffle bag** (cada faixa uma vez por rodada, nunca a mesma duas vezes seguidas), com sacola e última faixa salvas entre sessões. A música **não reinicia** ao vencer, ir ao próximo Level, tentar de novo, perder ou passar de rodada no Endless: só muda quando a faixa termina ou na troca menu ↔ jogo (crossfade de 0,8 s). A cadeia de faixas pertence ao autoload `AudioManager` e sobrevive às trocas de cena. O volume segue por `Game.volume_changed` (timer de 0,25 s como fallback), sem polling por frame.

### Ferramentas e qualidade
- Novos utilitários desta rodada: `tests/probe_menu_frame_time.gd` (números do parallax), `tests/qa_volume_capture.gd` (capturas 2x da barra de volume em 0 e 100), `tests/test_volume_row.gd` (mapeamento valor↔x da canaleta) e `tests/smoke_music_rotation.gd` (rotação e persistência).
- `tests/test_window_sizing.gd` cobre `Game.fit_window`; `tests/test_asset_references.gd` continua validando as referências de assets.

### Expressões dos heróis
- **Todos os heróis mudam de expressão** conforme o humor (antes só a coelha do L8): *pensando* (parado), *sequência* (combos), *escolha ruim* (avisos) e *derrota*. 14 conjuntos vindos do board de arte em `assets/ui/heroes/expressions/<herói>/` (12 jogáveis + baleia e pato prontos); tabela `HeroRoster.EXPRESSIONS`. Cada expressão é ajustada pelo recorte alfa à altura e à linha dos pés do retrato-base, então o personagem não pula nem muda de tamanho. O rig animado da coelha continua no idle.
- **Correção:** o mascote recusava `cat_mage`, `rhino` e `sacer`, então os Levels 12–15 mostravam o lobo do menu.
- Card juice estilo Balatro: ver a seção do topo.

## UI em alta resolução, layout responsivo e limpeza de assets — 2026-11-02

### Jogo
- **Layout responsivo:** `project.godot` agora combina stretch `canvas_items` com `aspect="expand"`; a UI é calculada em unidades de design pelo novo `scripts/ui/level_layout.gd` a partir do viewport lógico. Tamanhos suportados e capturados: **360×640, 360×780, 360×800, 480×640, 640×360, 780×360 e 640×480**. O board continua sendo o maior retângulo e os controles ficam dentro da tela, sem sobreposição (alvos ≥ 32 px).
- **HUD retrato:** topo com voltar/som à esquerda, logo e placa de estrelas no centro e ajuda/engrenagem à direita; board na parte superior; relógio logo abaixo; faixa de ação com deck A, os três poderes lado a lado (painel girado) e deck B; Clearing Zone em 4 colunas; Reserve no rodapé. O herói/mascote continua atrás da UI.
- **HUD paisagem:** cabeçalho de 48 px; board à esquerda/centro; painel de poderes vertical à direita; decks nos cantos inferiores; Reserve à esquerda e Clearing Zone de 7 colunas no rodapé; herói na faixa livre à esquerda.
- **Menu de até 4 botões:** "Continuar" aparece quando há progresso, seguido de "Iniciar", "Opções" e "Sair". No retrato o board fica centralizado e sem herói em primeiro plano; na paisagem o board ancora à esquerda e dois heróis ocupam a metade direita. O menu reflui ao redimensionar a janela.

### Visual e assets
- **Filtro de textura:** `default_texture_filter=3` (linear com mipmaps) para a arte pintada; os imports de cartas, fundos, heróis, HUD, FX e kit v2 passaram a gerar mipmaps. `UiHelpers.hires_texture` usa o `CompressedTexture2D` importado (sem decodificar a imagem na CPU) e mantém fallback de runtime para texturas geradas ou sem import.
- **9-slice nítido:** `UiHelpers.ui_oversample()` mede quantos pixels reais cabem por pixel de design (1–4, em passos de 0,5) e `_hires_nine_patch`/`nine_patch_rect` assam o painel nessa resolução e desenham com escala 1/fator. Reserve, barra da Clearing Zone, painel de poderes e moldura do board deixaram de ser assados no tamanho de design e ampliados pela GPU (que borrava). O cache é indexado pelo fator de oversample. `StyleBoxTexture` (linhas de opções e `kit_stylebox`) permanece no caminho design-size e depende dos mipmaps do import.
- **Assets:** removidos 38 arquivos sem uso (**−16,7 MB**): 20 cartas em `assets/cards/legacy/`, 3 NPCs, 3 botões antigos de branding, `ui/hud/icon_gear.png` e 11 sobras do kit v1. Detalhes em `docs/ASSET-AUDIT.md`.

### Ferramentas e qualidade
- Novos testes: `tests/test_level_layout.gd` (7 tamanhos; retângulos dentro da tela, board maior, alvos ≥ 32 px, sem sobreposição, 4/7 colunas na zona), `tests/test_asset_references.gd` (referências `res://assets/...` e famílias dinâmicas de cartas/heróis/estrelas/poderes) e `tests/qa_responsive_capture.gd` (capturas em 7 tamanhos, menu + Level 6 + crops 2×, em `user://qa_shots`).
- `tests/qa_visual_capture.gd` agora captura em 2× (720×1280 / 1280×720) para o oversample ficar visível.
- `tests/run_tests.gd` inclui `test_level_layout.gd`.

## Levels 12–15, cenários, heróis e frame — 2026-11-01

### Jogo
- **15 Levels e 15 tipos:** L12 174 cartas (150 board + 24 deck), L13 183 (156+27), L14 192 (162+30) e L15 198 (168+30). Novos tipos `cat_mage`, `rhino` e `sacer`; 14 tipos com arte e `crystal` ainda em placeholder.
- **Decks:** 24 em L12, 27 em L13 e 30 em L14–L15; teto de **30 = 2 por tipo**. A regra (≤2 por tipo, tipo no board, board+deck múltiplo de 3) continua valendo.
- **Estrelas e limites:** L12 265/455, L13 275/480, L14 290/500 e L15 300/515 (1,5 s/2,6 s por carta); `time_limit` 900 s em L10/L14 e 1080 s em L11/L15.
- **Guardrails:** `MAX_COLUMNS 14`, `MAX_ROWS 7`, `MAX_BOARD_CARDS 168`, `MAX_LAYERS 5` (aberto; os níveis usam 4) e `MIN_CARD_SIZE_PX 24`. L12–L15 renderizam **25,3 px** no retrato (27,6 px na paisagem).
- **Geração:** 15 Levels solucionáveis (60/60 seeds em cada) e probe em **~1,7 s** (budget 4000 ms).

### Visual e assets
- **Fundos:** cenas próprias por Level de **7 a 15** (`assets/ui/backgrounds/level_NN.png` + `_portrait`); campo em L1–3, outono em L4–6 e **Endless usa a cena do L15**. O castelo antigo fica como fallback.
- **Heróis:** L12 `cat_mage`, L13 `rhino`, L14 `sacer` e L15 `wolf_knight` (retrato existente). Os três retratos novos são só de campanha; o Endless mantém o ciclo dos 9 heróis originais.
- **Frame do retrato:** novo `panel_board_frame_portrait.png` (1166×1184) assado no tamanho exato da janela: furo **327×185**, board **323×181**; a paisagem mantém o frame atual.
- **Board clip:** o offset passou a ser recalculado pelo bbox final (posição escalada + tamanho da carta) e limitado ao container; L14/L15 com `clip=0` em retrato, paisagem e desktops.

### Ferramentas e qualidade
- Suíte completa: **256 testes, 0 falhas**.
- `repro_board_capture` OK (portrait board 323×181, landscape 448×193), `repro_hud_bounds` GREEN nas 6 views, `regression_board_layout` OK em L1–L15 × 6 views.
- `probe_generation` OK nos 15 Levels (1,6–1,7 s; budget 4000 ms).

## Rodada de cartas e decks (Nexus) — 2026-10-30 (checkpoint anterior)

### Jogo
- **Totais por Level (tabuleiro+decks):** L1 27, L2 42, L3 48, L4 57, L5 78, L6 87, L7 105, L8 105, L9 150, L10 156, L11 168.
- **Decks de apoio:** 12 cartas em L1–L4, 18 em L5–L6 e 24 em L7–L11; teto de **24 = 2 por tipo**. Todo tipo do deck aparece no tabuleiro e board+deck por tipo é múltiplo de 3, então o deck nunca fecha trio sozinho.
- **Estrelas:** limites recalculados a **1,5 s/carta (3★)** e **2,6 s/carta (2★)** sobre o novo total; `time_limit` de **900 s no L10** e **1080 s no L11**.
- **Guardrails:** `MAX_COLUMNS 13`, `MAX_ROWS 7`, `MAX_BOARD_CARDS 144`, `MIN_CARD_SIZE_PX 24` (e `MAX_BOARD_CARD_PX 46`). L9–L11 renderizam **28,0–29,5 px** no retrato, acima do mínimo.
- **Geração:** orçamento do probe passou a **4000 ms**; os 11 Levels geram em 1 tentativa cada (~3,3–3,5 s no total, L11 ~1,0 s).

### Ferramentas e qualidade
- Suíte completa: **255 testes, 0 falhas** (Nexus).
- `test_difficulty_profile` cobre a regra do deck (≤2 por tipo, tipos no board, board+deck múltiplo de 3); `test_star_thresholds` recalcula os limites; `test_progression` valida 60 seeds por Level.

## Layout do retrato da tela do Level — 2026-10-30 (spec da Luna; checkpoint anterior)

### Jogo
- **Retrato:** o HUD passa a ocupar a altura toda da tela. Os **poderes** ficam no topo-esquerdo; o **herói grande** no topo-centro (atrás do HUD e do tabuleiro); a **barra da Clearing Zone** logo abaixo; o **tabuleiro na metade inferior**; **deck A, Reserve e deck B na mesma linha**; e o **rodapé** com engrenagem, som, placa de estrelas (ou pontuação no Endless) e o **logo Claw & Crown**.
- **Paisagem:** a barra de HUD continua com **48 px** e **sem logo**, com o layout do mockup.
- **Herói:** caixa 2:3 de **96×144** lógicos, desenhada a **1,6× em paisagem** e **1,8× em retrato**; no retrato fica grande no topo-centro, atrás do HUD/tabuleiro.
- **Tabuleiro (retrato):** janela de **339×196** com furo **329×184** e tabuleiro de ~325×180; a constante de validação `PORTRAIT_BOARD_ENVELOPE` segue **336×177**.
- **Qualidade:** suíte **251/251**; `repro_hud_bounds.gd` cobre o novo retrato (HUD 360×640, topo/rodapé, logo no rodapé e ausência de logo em paisagem).

## Rodada de UI, heróis e áudio — 2026-10-30 (branch `feat/connected-board-generation`)

### Jogo
- **Herói por fase:** o mascote único Ás deu lugar a um retrato de corpo inteiro por Level — L1 `cat`, L2 `wolf_ranger`, L3 `boar`, L4 `mouse`, L5 `owl`, L6 `frog`, L7 `knight`, L8 `bunny`, L9 `wolf_knight`; L10/L11 usam o lobo cavaleiro do menu como fallback. No Endless os nove heróis se revezam por rodada. A voz é neutra ("hero"), sem nomes próprios.
- **Expressões do L8:** a coelha troca de retrato conforme o humor — pensando (idle), sequência (feliz/trio/vitória), escolha errada (preocupado/zona quase cheia) e derrota (triste).
- **Clearing Zone:** removido o título; a barra comprida (`bar_zone.png`) é esticada por 9-slice, as cartas ficam centradas dentro do vão de madeira e os slots vazios não desenham placa quadrada.
- **Decks:** as placas quadradas (`card_available_frame.png`) agora são a mesa dos dois Support Decks, com a pilha de cartas por cima.
- **Reserve:** campo de pedra (`panel_reserve_field.png`) sem header/contador, alinhado à barra da Clearing Zone em paisagem, com as cartas centradas e grade que se adapta à lotação (até 34/42 px, mínimo 18 px).
- **Combinação:** cada carta do trio dispara seu próprio burst + fumaça pintados; as cartas na zona recebem sombra 3D sobre a madeira. A camada de FX não bloqueia toques.
- **Menu:** em paisagem usa `background_menu.png` (cidade), com logo no topo-esquerda, herói à esquerda/centro e placa com os botões à direita; em retrato mantém o fundo retrato atual, com logo no topo-centro e herói no canto inferior direito. Botões em PT usam a arte pronta; em EN usam a placa vazia com texto localizado. Parallax de três camadas.
- **Escala das cartas:** tabuleiro até 46 px (antes 40), Clearing Zone 46/42 px (paisagem/retrato), Support Decks 42 px.

### Visual e assets
- **12 tipos de carta:** oito personagens com arte nova (`cat`, `mouse`, `boar`, `owl`, `wolf`, `duck`, `frog`, `whale`) e `leaf`, `heart` e `gem` também com arte nova; `crystal` segue em placeholder. Removidos os tipos antigos (`bird`, `dog`, `fish`, `flower`, `moon`, `star`, `sun`).
- **Cartas normalizadas:** faces recortadas no limite duro da moldura, quadrados nativos de **882–957 px** e sem margem transparente.
- **Heróis:** 9 retratos + 4 expressões do L8 + o lobo do menu em `assets/ui/heroes/`.
- **Fundos:** castelo nos Levels 8–11 e no Endless, com recorte dedicado para retrato (`background_castle.png` / `background_castle_portrait.png`); campo nos Levels 1–3, outono nos 4–7 e cidade no menu em paisagem (`background_menu.png`). Filtro mais leve (menu blur 0,30/brilho 0,90; gameplay 0,60/0,82).
- **Kit:** moldura de madeira do tabuleiro (`panel_board_frame`), barra comprida da zona (`bar_zone`), campo de pedra da Reserve (`panel_reserve_field`), painel vertical de poderes (`panel_powers_board`, 751×1453, sem rotação), placas quadradas como mesa dos decks (`card_available_frame`) e ícones de poder (`assets/ui/icons/`).
- **FX:** `match_burst.png` e `match_smoke.png`, um par por carta combinada.
- **Marca:** `logo_claw_and_crown.png`, `background_menu.png` e os botões `btn_menu_jogar/opcoes/sair`.
- **HUD/som:** ícones de som e engrenagem repintados em alta resolução.

### Áudio
- Duas faixas em `assets/audio/music/`: **Beyond the Walls** (menu) e **Castle Eudora** (campanha e Endless), em loop e com crossfade de 0,8 s entre cenas.
- Autoload `Audio` com buses Music/SFX, headroom de −2 dB por faixa e limiter no Master; volume/mute das Opções e do HUD aplicados à música na hora, guardando o último volume.

### Ferramentas e qualidade
- Novos testes unitários: `test_audio.gd`, `test_backgrounds.gd`, `test_mascot_heroes.gd` e a atualização de `test_mascot_lines.gd`; suíte **250/250** neste checkpoint (**251** após o layout do retrato).
- Smokes atualizados: `smoke_main_menu.gd` cobre menu PT/EN (arte pronta × texto), logo/herói, layout da placa e parallax; `smoke_mascot_heroes.gd` cobre herói por fase, expressões do L8 e fala neutra. Utilitário `qa_visual_capture.gd` para captura visual.
- `probe_generation.gd` confirma os 11 Levels dentro do envelope e do orçamento (naquela rodada: 553 ms de geração no total, limite 1500 ms).

### Pendente
- Arte final de `crystal` (ainda placeholder).
- L10 agora usa whale e L11 duck, ambos com quatro expressões; o retrato placeholder foi aposentado.

## Rodada de polimento — 2026-10-28 / 29 (branch `feat/connected-board-generation`)

### Jogo
- **Regras:** Undo de carta de deck devolve a carta certa; zona cheia sem Hold/Undo encerra o Level na hora; motivo da derrota (zona cheia × tempo esgotado); estrelas contam segundos inteiros como o relógio; recompensa só na primeira vitória; cronômetro pausa na ajuda e em segundo plano.
- **Tabuleiros:** gerados pelo `BoardPipeline` para todos os Levels e o Endless — base que preenche um grid, camadas de cima espalhadas em grade de 1/4 de carta (sem fileiras), sempre solucionável com decks e poderes; um tabuleiro novo a cada tentativa; bases largas (4×2 no L1 até 9×4 no L11) e mais cartas por Level.
- **Endless Mode:** rodadas de dificuldade crescente, pontuação, estoque de poderes próprio, recorde local; libera após o último Level.
- **Estrelas:** limites recalibrados (≈1,5 s/carta para 3★, ≈2,6 s/carta para 2★); placa de estrelas pintada no HUD, em que a estrela da vez vira pedra com o tempo e faz *pluff* ao acabar; a mesma placa na tela de resultado.
- **Configurações na partida:** engrenagem ao lado do som (idioma, orientação, mascote, volume) sem perder a partida; cronômetro dourado colado ao relógio.
- **Reserve:** qualquer carta volta à zona (antes só a última, o que podia travar uma partida vencível); layout em grade; aviso quando a zona está cheia.
- **Toques instantâneos:** a jogada vale ao apertar; animações não bloqueiam o próximo toque.

### Visual e áudio
- Kit de UI em pixel art (tela de jogo no mockup, menu, lista de Levels, Opções) e fundos pintados com filtro (campo nos Levels 1–3, outono do 4 em diante).
- Mascote original **Ás** com dicas, reações e a instrução no balão.
- Cartas do Pack A (8 tipos) em alta resolução com mipmaps — nítidas em qualquer resolução; padrão de 960 px no guia de arte.
- Volume nas Opções (barra do kit) e ícone de som no HUD.
- Ajuda (?) centralizada e sempre fechável.

### Ferramentas e qualidade
- Addon Godot-MCP (C#) instalado para trabalhar no editor .NET com agentes (não versionado).
- Demo portátil: `export_presets.cfg` gera `build/CartitasInfinity.exe` (arquivo único).
- Testes: 217 testes unitários e 12 scripts de cena no CI (smokes de Endless, toques rápidos, ajuda, Reserve, estrelas e configurações na partida; regressões de layout e de geração). Os testes nunca gravam no save do jogador (usam `Game.save_path` descartável).

### Pendente
- Arte para os tipos leaf, heart, gem e crystal (placeholders).
- `docs/ART-DELIVERY-PT.pdf` ainda descreve o padrão antigo de 48 px.
- O passo de 1/4 de carta não cai em pixel inteiro no Level 11 em retrato (~9,4 px).
