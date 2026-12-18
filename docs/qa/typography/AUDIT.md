# Auditoria tipográfica — Cartitas Infinity

**Fase:** auditoria (leitura + capturas; nenhuma tela, fonte ou arte do jogo foi editada).  
**Checkout observado:** Godot 4.7, branch `feat/levels-16-30`; design viewport 640×360 landscape / 360×640 portrait.  
**Resultado resumido:** o problema de serrilhado nas Opções é compatível com amostragem nearest de uma fonte bitmap de 80 px reduzida para 14–16 px. Além disso, há fontes sem padrão compartilhado, vários textos com 7–11 px lógicos, dois popups de combo com o mesmo posicionamento vertical a rever e dois caracteres da Localizer que não existem no atlas.

## 1. Escopo e método

- Li `CONTEXT.md`, `docs/spec-levels-16-30-memory.md`, `project.godot` e os construtores de texto/UI em `scripts/ui/`.
- Conferi o atlas BMFont, os parâmetros de importação e a cobertura dos valores PT/EN em `scripts/ui/localizer.gd`.
- O repositório já tinha alterações não relacionadas e arquivos de outros agentes. **Não alterei `scripts/`, `scenes/`, `assets/` nem arquivos compartilhados.** Criei somente `tests/capture_typo_memory_en.gd` para preencher a captura inglesa da Memória; as imagens estão em `docs/qa/typography/audit/`.
- Foram gerados **239 PNGs** de evidência. As capturas usam Godot 4.7 em janela com GPU (OpenGL Compatibility / NVIDIA RTX 5070). `root.get_texture()` não fornece captura visual útil em `--headless`; por isso não usei `--headless` nos scripts de captura. Não rodei a bateria.
- Capturas bem-sucedidas: menu, Opções principal/som/vídeo, mapa, HUD, Coleção, Memória, balões/tutorial, combo, resultados, loading e prova isolada da fonte. Os scripts de captura que exibiram resumo concluíram sem falhas, exceto a observação de final-art abaixo.
- `capture_final_art.gd` salvou as imagens, mas saiu com código 1 porque o teste de captura espera que o overlay também registre `final_art_unlocked` (`marked_shown=false` nas três vistas); a abertura/fechamento visual ocorreu. Não usei esse resultado para validar comportamento de desbloqueio.

## 2. Diagnóstico do serrilhado

### Evidência técnica

| Fonte | Estado observado |
|---|---|
| `assets/ui/settings/font/settings_glyphs.fnt` | BMFont, `size=80`, `smooth=1`, `aa=1`, `chars count=122`, atlas 1024×512, `padding=0`, espaçamento 2 px; `lineHeight=89`, `base=72`. |
| `assets/ui/settings/font/settings_glyphs.fnt.import` | Importador `font_data_bmfont`, `scaling_mode=2`, `compress=true`; não define geração de mipmaps. |
| `assets/ui/settings/font/settings_glyphs.png.import` | `importer="skip"`; atlas PNG cru, sem configuração importada de mipmaps/filtro. |
| `project.godot` | `window/stretch/mode="canvas_items"`, viewport lógico 640×360 e `rendering/textures/canvas_textures/default_texture_filter=3`. O valor 3 é `TEXTURE_FILTER_NEAREST_WITH_MIPMAPS`. |
| `scripts/ui/settings_ui.gd` | `SettingsUi.apply_font()` aplica o BMFont às Opções; linhas usam 14–16 px lógicos e o título, aproximadamente 24–29 px. `fit_text()` reduz largura até 9 px, sem validar a altura/caixa visual dos glifos. |

`aa=1` e `smooth=1` indicam a rasterização/geração do atlas original; **não transformam o atlas em vetor**. Os glifos têm pixels de origem de 80 px. Em um rótulo de 14–16 px lógicos, a fonte reduz o desenho aproximadamente 5–6× (mesmo com o canvas ampliado para uma janela 1,25–2×, continua havendo redução). O título maior conserva mais amostras e traços, portanto parece mais nítido; não é uma fonte diferente.

O fator mais provável é o filtro: `NEAREST_WITH_MIPMAPS` escolhe amostras de texel nearest, e o BMFont importado não solicita mipmaps (o `FontFile.generate_mipmaps` do Godot tem default `false`). A textura usada pelo texto não recebe a configuração linear que scripts como `UiHelpers.hires_texture()` aplicam explicitamente a várias artes. A redução fracionária em `canvas_items` torna os degraus mais visíveis. A documentação Godot 4.7 descreve o filtro 3 como pixelado de perto e suave à distância; o filtro 4 (`LINEAR_WITH_MIPMAPS`) suaviza as duas situações.

Referências oficiais: [CanvasItem.TextureFilter](https://docs.godotengine.org/en/4.7/classes/class_canvasitem.html#enum-canvasitem-texturefilter), [FontFile.generate_mipmaps](https://docs.godotengine.org/en/4.7/classes/class_fontfile.html#class-fontfile-property-generate-mipmaps), [FontFile MSDF](https://docs.godotengine.org/en/4.7/classes/class_fontfile.html#class-fontfile-property-multichannel-signed-distance-field).

### Opções de correção e recomendação

| Opção | Benefício | Limite/risco |
|---|---|---|
| Trocar para filtro linear (e comparar com `LINEAR_WITH_MIPMAPS`) e gerar mipmaps para o BMFont | Experimento barato; melhora a redução e pode reduzir o serrilhado sem trocar a estética. | Filtro linear sozinho pode borrar. O atlas tem `padding=0` e pouco espaço entre glifos; mipmaps podem misturar glifos vizinhos/cores. Não recupera detalhe já perdido em tamanhos muito pequenos. Precisa A/B em device, em PT/EN e nos quatro viewports. |
| Gerar atlas bitmap em várias resoluções e selecionar o mais próximo ao tamanho de saída | Preserva precisamente o desenho customizado, inclusive nos textos pequenos. | Aumenta assets/manutenção; requer fonte mestra ou processo de geração, gutters adequados e uma regra central de seleção. Um atlas de 80 px continua ruim quando usado a 8–16 px. |
| Importar o master vetorial original do SettingsGlyphs como TTF/OTF dinâmico | **Recomendado se o artista/fornecedor tiver o master.** O TextServer rasteriza para o tamanho real, com hinting/oversampling; mantém a identidade da família e permite a mesma API nos widgets. | Não achei TTF/OTF do SettingsGlyphs no checkout. Não se deve “vetorizar” o PNG e prometer o mesmo contorno: isso é reconstrução, não recuperação fiel. |
| Gerar MSDF a partir do master vetorial | Redimensionamento amplo sem serrilhado de textura e adequado a escalas variáveis. | Não recupera contornos a partir do `.fnt`/PNG; MSDF não usa hinting e pode perder nitidez em texto de 8–12 px. Recomendo validar lado a lado com rasterização dinâmica antes de torná-lo a única técnica. |

**Recomendação principal:** pedir/recuperar o master vetorial do SettingsGlyphs. Usar uma `FontFile` dinâmica como fonte de UI compartilhada, com rasterização/hinting e oversampling moderado nos tamanhos de texto; reservar MSDF para tamanhos/escala muito variáveis se a comparação confirmar legibilidade pequena. Antes disso, não espalhar o atlas de 80 px pelo jogo. Se o master não existir, manter o BMFont apenas nos títulos/placas grandes e solicitar uma família de UI vetorial coerente ou produzir atlas bitmap multi-resolução com padding/gutters. Testar `LINEAR`/mipmaps como correção temporária, não como garantia de qualidade.

**Nota sobre a origem:** a busca por `.ttf`, `.otf` e `.woff` em `assets/` encontrou apenas `assets/ui/loading/font/PirataOne-Regular.ttf`. Não há master vetorial de SettingsGlyphs neste checkout.

## 3. Cobertura de caracteres

Comparei os valores PT/EN de `Localizer.STRINGS` com os `char id` do `.fnt` (sem comentários). Os caracteres básicos ASCII usados em rótulos e formatação — letras A–Z/a–z, números, `x`, `/`, `:`, `%`, `+`, parênteses, hífen ASCII, apóstrofo, pontuação e espaços — estão no atlas. O conjunto latino usado em português também está coberto: `á à â ã ç é ê í ó ô õ ú ü` e maiúsculas correspondentes (`Á À Â Ã Ç É Ê Í Ó Ô Õ Ú Ü`). Há ainda reticências (`…`), euro, infinito e nota musical.

**Faltam no atlas, mas aparecem em strings localizadas:**

- `–` — U+2013 EN DASH (`map_more_levels`, `lock_hint_levels`, `lock_hint_soon`);
- `·` — U+00B7 MIDDLE DOT (`hud_progress`, `endless_round`).

Também não pertencem aos 122 glifos e devem continuar numa fonte de símbolos/arte ou ser adicionados antes de tornar SettingsGlyphs global: `★`/`☆` (estrelas), `✦` (score), `×` (fallback do botão fechar), `‹` e ícones emoji como `🔒`. Hoje alguns desses caminhos usam `UiHelpers.symbol_font()` (Segoe UI Emoji/Symbol, Noto Color Emoji, Arial) ou PNG. `SystemFont` varia entre plataformas; não é uma solução garantida para fonte global.

## 4. Inventário de textos renderizados

“Fonte padrão” abaixo significa a fonte herdada do tema/`ThemeDB.fallback_font` do Godot, porque `project.godot` não define uma família de texto do jogo. A fonte fallback do engine é consistente, mas não carrega a identidade SettingsGlyphs; os fallbacks de glifo/símbolo podem depender do sistema. `UiHelpers.symbol_font()` solicita Segoe UI Emoji/Symbol, Noto Color Emoji e Arial. `UiHelpers.warm_theme()` configura cores/contorno, mas não define `font`.

| Tela/componente | Origem e construtor | Fonte e tamanho observado | Alinhamento / diagnóstico |
|---|---|---|---|
| Menu principal — marca | `scripts/ui/main_menu.gd` `_make_logo()` | PNG `assets/ui/branding/logo_claw_and_crown.png`; texto não é Label. Fallback live: sistema, 30–34 px. | Arte mantém proporção; palavra “Claw & Crown” é embutida e não localizada. Fallback não usa a tipografia custom. |
| Menu — Play/Options/Quit/Continue e Collection | `main_menu.gd` `_make_menu_button()`, `_make_v2_icon_button()` | Legendas principais estão embutidas em PNGs locais PT/EN; fallback de Label herda tema. Estrelas usam `UiHelpers.symbol_font()` e tamanho de HUD. | Texto não pode ser redimensionado/fit por Label; o fit é o da imagem inteira. Conferir as variantes PT/EN em cada tamanho, não tentar corrigir o PNG por código. |
| Mapa — header | `scripts/ui/level_select_map.gd` `_layout_header()` | Fonte de tema padrão; título 15 px, status 9 px, total de estrelas 13 px. | Título/status são clipados (`clip_text=true`); status de 9 px é pequeno em mobile. Numerais dos nós estão no mapa pintado, não em labels individuais (botões têm fonte 1 px). |
| Mapa — chips Infinito/Memória e cadeado | `level_select_map.gd` `_make_endless_button()`, `_make_memory_button()`, `_make_map_label()`, `_fit_label()` | Tema padrão; Infinito 12 px, Memória 13 px, tooltip segue `TooltipLabel` do tema, sem tamanho explícito. | Chips têm pouco espaço; EN `Endless` + recorde é a linha mais larga. Dicas são medidas e quebradas em linhas, mas dependem do tema/OS. Memória centraliza o label no row; falta fallback mínimo comum. |
| Level — cabeçalho, relógio, logo e contadores | `scripts/ui/level_screen.gd` `_build_hud()`, `_make_pill_label()`, `_build_hud_pills()` | Tema padrão para texto; nível 14 landscape/10 portrait; relógio depende do layout (≈10–12); estrela/progresso 9 px, reduzível até 7; score usa SystemFont de símbolos. | Labels em pills usam alinhamento central e sombra; o título portrait a 10 px e os indicadores de aro 7–9 px são pequenos. `·` da progressão EN não está no atlas BMFont, mas a UI atual herda outra fonte. |
| Level — poderes, pilha e decks | `level_screen.gd` `_make_power_button()`, `_build_reserve_tab()`, `_build_deck_slot()` | Nomes dos poderes 7–8 px; contador `xN` 10–11; contadores de deck/reserva cerca de 9–11. Tema padrão. | Nomes de poder e contadores são microtexto de baixa leitura (apesar de ícone+contraste). O contador usa `x` ASCII, coberto pelo atlas. |
| Level — corrente/cadeado | `level_screen.gd` `_make_lock_overlay()`, `_layout_lock_overlay()` | Número da corrente: `max(10, badge_size×0.58)`; herda tema padrão. | Centralizado no badge, mas depende do tamanho do cartão (pequeno em cartas compactas). Requer checagem de ascender/contorno em 25 px de carta. |
| Level — encomenda e rajada | `level_screen.gd` `_build_order_plate()`, `_sync_order_plate()`, `_build_gust_counter()` | Progresso da encomenda 12 px; jogadas restantes 7 px; bônus `+10 s` 13 px; contador da rajada ≈10 px. Fonte de tema. | Número da encomenda centraliza verticalmente; jogadas de 7 px são ilegíveis em tela de telefone. Bônus centralizado em caixa 64×22, com contorno 4, pode ficar apertado. Rajada é só numeral; não depende de tradução. |
| Level — balão do herói e instrução | `scripts/ui/mascot.gd` `_show_bubble()` + `scripts/ui/speech_bubble.gd` `set_text()`; balão de fallback em `level_screen.gd` `_show_instruction_bubble()` | Tema padrão; preferred 10 px, mínimo 8, até 2 linhas. Fallback instrução 9 px. | Centralizado nos eixos, reflow/fitting medido, não deixa texto transbordar: se não couber esconde/tenta outra banda. Robustez geométrica boa, porém fonte 8–10 é pequena; fonte herdada muda por plataforma. |
| Tutorial — balão, “toque para continuar” e Skip | `scripts/ui/tutorial/tutorial_director.gd` `_build()`, `_show_text()`, `place_skip()` + `SpeechBubble` | Balão 8–10; continue 9; Skip 13 até 8 e depois versão curta 12 até 7. Tema padrão. | Texto tenta escolher posição livre e a placa limita linhas; excelente proteção contra cartões, mas os menores tamanhos ficam abaixo do padrão legível. `clip_text` no Skip depende da medição horizontal. |
| Pause/Configurações do Level | `level_screen.gd` `_build_pause_overlay()`, `_build_settings_overlay()`; `settings_ui.gd` `title_plate()`, `apply_row()`, `fit_text()` | BMFont SettingsGlyphs quando o pack está disponível; título 0.62×altura da placa, linhas 14–16, shrink mínimo 9. Som 12–14. | Título centraliza no espaço de pedra; linhas têm margem de ornamentos e largura medida. Risco de pixelização é o mesmo BMFont. `fit_text` é horizontal; precisa medir limites visuais verticais e baseline. |
| Opções principais / Som / Vídeo-Display / Device | `scripts/ui/main_menu.gd` `_build_options()`, `_make_option_row()`; `settings_ui.gd` `add_sound_rows()`, `add_display_rows()` | Opções: SettingsGlyphs 16 portrait/14 landscape e encolhe até 9. Som: SettingsGlyphs 14 portrait/12 landscape; restore 14. Rodapé: palavra 9, número 8. | Retrato e paisagem usam números de linhas diferentes. Rodapé de versão está claramente pequeno no capture. Opções com EN/PT longa podem chegar a 9; não encolher além do piso sem reflow. O teste atual mostra `Orientação: Paisagem` no layout landscape com margem; **não captura** o caso do usuário em retrato com seleção “Paisagem”. Som/Vídeo parecem centralizados no capture landscape; investigar novamente a captura específica do usuário em retrato, pois a alegação não foi reproduzida aqui. |
| Vitória/derrota e Infinito | `level_screen.gd` `_show_victory_screen()`, `_show_defeat_screen()`, `_show_endless_end()`; `scripts/ui/result_panel.gd` | Títulos e labels de ação majoritariamente PNG localizados. Fallback ao vivo: título 26–30. Resultado: 13/11 px; combo 13; falas do herói 11; score principal 40. | Controles de ação têm texto em imagem (sem fit do texto); detalhes do resultado usam Labels e o tempo pode acrescentar “New record!”. `ResultPanel` usa `clip_text=true`, então conferir a linha em inglês quando medalha reduz a coluna. Texto de herói 11 é pequeno. |
| Level — combo e popups de pontos | `level_screen.gd` `_show_combo_popup()` / `_pop_score()` | Combo: tema padrão, calcula tamanho pela caixa e reduz até 8 px; pontos +N 14 px. | O combo está geometricamente dentro da caixa calculada, porém captura mostra baseline/miolo visual abaixo do centro da placa. Mesma implementação repetida na Memória; corrigir ambas no mesmo turno, depois de aprovação do dono do arquivo. |
| Memória — seleção de mesas | `scripts/ui/memory_screen.gd` `_build_select()`, `_make_table_button()` | Título 20–22, número 21–26, nome/recorde 9–10; tema padrão. | Números e títulos centralizados. Labels de mesa/recorde a 9–10 px são pequenos; tooltip de bloqueio depende de tema padrão. Captura visual PT da seleção ainda não está no índice principal; a tela de jogo está capturada. |
| Memória — partida/HUD/resultado/Pause | `memory_screen.gd` `_build_game()`, `_build_stats()`, `_build_result_overlay()`, `_make_pause_row()` | Badge de mesa 18; Score/Time títulos 9–10 e valores 14–18; fim 18/11/32/13; botões 13; popup +N 14; pause reutiliza SettingsGlyphs 14–16. | Títulos e valores centralizados. 9–10 px são pequenos; botão `Back to tables` deve ter fit para EN. Combo copia o desalinhamento do Level. |
| Coleção — grid, páginas e detalhe | `scripts/ui/collection_screen.gd` `_build_header()`, `_make_slot()`, `_build_detail()` | Título 18, contador 14/SystemFont, Level por card 8–13, estrelas via PNG (fallback SystemFont), nome 20, lore 13 e fit até 9. | Detalhe centralizado no retrato/esquerda em landscape, com wrap; o fit lê altura/largura. Progresso de arte final em thumbnail usa 6–9 px; badge de placeholder 10–14. Esses microtextos são candidatos a alterar espaço/layout, não só encolher. |
| Hero Card reveal | `scripts/ui/hero_card_reveal.gd` `_build()`, `_label()`, `_option_button()` | Título 22–24, nome 16, lore 11; opção secundária usa SettingsGlyphs 14; botão principal é texto PNG. | Coluna central em landscape/início em retrato; lore quebra linha. Lore 11 e os dois sistemas de fonte (default + SettingsGlyphs) divergem. |
| Final art reveal | `scripts/ui/final_art_reveal.gd` `_build()` | Título 20/22, badge placeholder calcula pelo quadro (mínimo 28), Continue é PNG local. | Título centralizado; o tamanho fixo de 30 px de altura da caixa merece revisão para texto PT longo. Badge pode ser grande, mas não é corpo. Captura gerada, assert de unlock do script falhou (ver §1). |
| Help / Como jogar | `scripts/ui/help_panel.gd` `build()` / `_add_tabs()`; `scripts/ui/tutorial/how_to_play.gd` `_fit_caption()` | Título até 20, corpo 14→11 e usa ScrollContainer; tabs 15→8; legenda de vignette 14→9. Tema padrão. | Corpo tem proteção de scroll e tabs são centralizadas; captions em 9 e tab em 8 são pequenas, EN é mais larga. |
| Loading | `scripts/ui/loading_screen.gd` `_build_text()` / `_text_box()` | `PirataOne-Regular.ttf`, tamanho calculado pela largura da cena; contorno e sombras em camadas. | Centraliza a composição e reduz para caber. É uma exceção deliberada e visualmente distinta; manter ou unificar depende de decisão de direção de arte. Não é SettingsGlyphs e é o único TTF encontrado. |

### Texto embutido em PNG (relatar, não refazer arte)

Estes rótulos não são Labels e não podem ser corrigidos por tamanho/fonte no código; preservo as artes sem proposta de refazê-las:

- Marca: `assets/ui/branding/logo_claw_and_crown.png` (Claw & Crown).
- Menu: `assets/ui/kit/v2/Iniciar).png`, `Opcoes_.png`, `sair_.png`, `Continuar_.png` (PT); `Layer 3.png`, `Options_en.png`, `Layer 1.png`, `Layer 2.png` (EN). Os nomes usados estão nas tabelas de `main_menu.gd` e `level_screen.gd`.
- Defeat: `assets/ui/defeat/defeat_title_pt.png`, `defeat_title_en.png`, `defeat_retry_pt.png`, `defeat_retry_en.png`, `defeat_quit_pt.png`, `defeat_quit_en.png`.
- Victory: `assets/ui/victory/victory_title_pt.png`, `victory_title_en.png`, `victory_retry_pt.png`, `victory_retry_en.png`; os botões Continue/Next/Exit reaproveitam as variantes do kit acima.
- Fallbacks antigos de título de Opções: `assets/ui/kit/v2/config_2.png`, `Configu.png`. O header atual usa texto vivo `SettingsUi.title_plate()` sobre a placa; as artes da placa/linhas de opções não têm texto.
- Os nomes/números desenhados no mapa (`assets/ui/map/world_map.png`) são arte; o código dos botões de nó usa tamanho de fonte 1 para não acrescentar uma segunda legenda.

Não redesenhar, limpar ou substituir texto nessas imagens durante esta auditoria/correção tipográfica. Ajustes de escala do próprio botão ainda precisam ser revisados como arte inteira.

## 5. Padrão tipográfico proposto

Valores em **Design Size px**, isto é, no espaço 360×640/640×360, não pixels físicos do screenshot.

| Papel | Faixa de início | Piso proposto |
|---|---:|---:|
| Título de página/placa | 22–28 | 18 |
| Ação principal | 16–18 | 14 |
| Ação secundária/tab | 14–16 | 12 |
| Corpo / explicação | 14–16 | 12 (com scroll/reflow antes de reduzir) |
| Balão do herói | 12–14 | 11; reescrever/reflow quando não couber, não esconder em silêncio |
| HUD — rótulo | 12–14 | 11 |
| HUD — número principal | 16–20 | 14 |
| Metadado (versão, ajuda secundária) | 10–12 | 10 |
| Texto auxiliar em carta/ícone | 10–12 | 10; preferir símbolo/ícone sobre frase longa |

**Regra de placa/botão (fração da arte visível, não px fixo):** respeitar os ornamentos/slices da própria arte e medir o “miolo” seguro; como ponto de partida, manter texto de ação dentro de 68–76% da largura visível de uma placa longa, com pelo menos 10–12% de respiro lateral por lado. Em título com emblema/engrenagem, usar somente a faixa de pedra disponível e preservar 6–8% de respiro de cada extremidade dessa faixa. Em balão, manter glifos e contorno dentro do pergaminho e longe dos rubis, com pelo menos 8–10% de folga horizontal/vertical; limitar explicitamente o número de linhas.

**Fit:** medir cada string localizada em EN e PT com a fonte real, caixa final, outline e largura útil. Reduzir em passos apenas até o piso do papel; se não couber, quebrar linha/aumentar a placa/encurtar a tradução/reorganizar os elementos. Nunca confiar somente em `clip_text`; marcar em teste quando a rotina atinge o piso. Não reduzir texto de ação abaixo de 14 px nem texto corrido abaixo de 12 px.

**Centralização:** para ações e títulos, centralizar horizontalmente e verticalmente na área segura, não na imagem inteira se o desenho tiver emblema assimétrico. Alinhar pelo baseline calculado a partir de ascent/descent da fonte (para a caixa central, `baseline = center_y + (ascent - descent) / 2` antes do ajuste óptico/outline), e conferir os glifos extremos com acento/descendente. `SettingsGlyphs` declara `lineHeight=89`, `base=72`: a caixa de linha não é visualmente simétrica; um `Label` centralizado pela caixa pode parecer alto/baixo mesmo com alinhamento matemático correto. Para fontes raster bitmap, comparar alpha bounds da string, não apenas tamanho lógico do Control.

**Cor/contorno:** sobre pergaminho claro, tinta escura `#3a2410`; sobre madeira/cena, texto claro `#fff1d2` ou dourado `#ffe36e` com fundo/placa e contorno escuro de aproximadamente 1–2 px em 12–16 px. Sombra curta (1–2 px) só sobre fundo pintado. Não manter outline 3–4 px sobre fonte de 7–10 px; ele fecha contraformas e engorda as letras. Verificar contraste no estado normal, disabled e pressed.

**Ponto único no código:** centralizar a política em uma API de tipografia compartilhada (`UiHelpers` ou um `UiTypography` usado por `UiHelpers`), com roles, fonte principal/fallback de símbolos, `apply_text_role()`, medição/fit com pisos e helper de baseline. `SettingsUi` deve continuar sendo o adaptador de arte/9-slice, chamando a API comum; não deve ser a dona da fonte de HUD, Help, Memória e Coleção. O tema base do jogo precisa definir a mesma família dinâmica; símbolos ficam explicitamente em uma fonte de símbolos com fallback determinístico ou em PNG.

## 6. Evidência visual

Todos os arquivos mencionados estão em [`docs/qa/typography/audit/`](audit/). Capturas principais (cada par cobre PT/EN e portrait/landscape):

| Vista | PT | EN |
|---|---|---|
| Menu, retrato 360×640 | [menu](audit/typo_menu_pt_portrait_360x640_fresh.png) | [menu](audit/typo_menu_en_portrait_360x640_fresh.png) |
| Menu, paisagem 640×360 | [menu](audit/typo_menu_pt_landscape_640x360_fresh.png) | [menu](audit/typo_menu_en_landscape_640x360_fresh.png) |
| Opções, retrato 360×640 | [menu](audit/typo_settings_pt_menu_portrait_360x640.png) | [menu](audit/typo_settings_en_menu_portrait_360x640.png) |
| Opções, paisagem 640×360 | [menu](audit/typo_settings_pt_menu_landscape_640x360.png) | [menu](audit/typo_settings_en_menu_landscape_640x360.png) |
| Mapa | [retrato](audit/typo_map_pt_portrait_360x640.png) / [paisagem](audit/typo_map_pt_landscape_640x360.png) | [retrato](audit/typo_map_en_portrait_360x640.png) / [paisagem](audit/typo_map_en_landscape_640x360.png) |
| HUD Level | [retrato](audit/typo_hud_pt_portrait.png) / [paisagem](audit/typo_hud_pt_landscape.png) | [retrato](audit/typo_hud_en_portrait.png) / [paisagem](audit/typo_hud_en_landscape.png) |
| Combo | [retrato](audit/typo_combo_pt_portrait.png) / [paisagem](audit/typo_combo_pt_landscape.png) | [retrato](audit/typo_combo_en_portrait.png) / [paisagem](audit/typo_combo_en_landscape.png) |
| Balão do herói | [PT 360×640](audit/typo_bubble_360x640_pt_2_hint_covered.png) / [PT 640×360](audit/typo_bubble_640x360_pt_2_hint_covered.png) | [EN 360×640](audit/typo_bubble_360x640_en_2_hint_covered.png) / [EN 640×360](audit/typo_bubble_640x360_en_2_hint_covered.png) |
| Som/Display | [Som PT](audit/typo_sound_pt_menu_sound_portrait_360x640.png), [Display PT](audit/typo_display_pt_menu_display_portrait_360x640.png) | [Som EN](audit/typo_sound_en_menu_sound_portrait_360x640.png), [Display EN](audit/typo_display_en_menu_display_portrait_360x640.png) |
| Coleção | [PT portrait](audit/typo_collection_pt_portrait_top.png) / [landscape](audit/typo_collection_pt_landscape_top.png) | [EN portrait](audit/typo_collection_en_portrait_top.png) / [landscape](audit/typo_collection_en_landscape_top.png) |
| Memória — partida | [PT portrait](audit/memory_table1_portrait.png) / [landscape](audit/memory_table1_landscape.png) | [EN portrait](audit/typo_memory_en_table1_portrait_360x640.png) / [landscape](audit/typo_memory_en_table1_landscape_640x360.png) |
| Painel de resultado (medalha) | [portrait](audit/typo_result_360x640_pt_medal.png) / [landscape](audit/typo_result_640x360_pt_medal.png) | [portrait](audit/typo_result_360x640_en_medal.png) / [landscape](audit/typo_result_640x360_en_medal.png) |
| Loading | [PT portrait](audit/typo_loading_pt_portrait_360x640_c1.png) / [landscape](audit/typo_loading_pt_landscape_640x360_c1.png) | [EN portrait](audit/typo_loading_en_portrait_360x640_c1.png) / [landscape](audit/typo_loading_en_landscape_640x360_c1.png) |

Também há capturas extras de Continue/progresso, mutado, estados Display/Keep, cinco páginas “Como jogar”, Memory Table 5, crops de combo e prova isolada SettingsGlyphs (`typo_settings_font_proof.png`). O material completo inclui configurações de resolução/tela larga e pode ser aberto por nome na pasta audit.

**Notas visuais preliminares:** no Settings landscape do checkout, “Orientação: Paisagem”, Som e Vídeo permanecem dentro das placas e parecem centrados; a captura portrait usa estado “Retrato”, portanto não confirma a string mais longa “Orientação: Paisagem” na tela portrait reportada pelo usuário. A placa do combo confirma o texto visualmente abaixo do centro do miolo em portrait e landscape. As labels da faixa superior do HUD, as mini labels da Memória e os campos de 7–9 px demonstram baixa legibilidade em comparação com botões/títulos.

## 7. Plano de correção por turnos/arquivo

Não executar sem liberação do orquestrador por etapa. `level_screen.gd`, `level_select_map.gd`, `memory_screen.gd`, `localizer.gd`, `save_manager.gd` e `progress_manager.gd` são arquivos compartilhados; antes de cada edição deles, pedir confirmação de turno. `collection_screen.gd` e `final_art_reveal.gd` já aparecem alterados neste checkout por trabalho existente: confirmar também o owner antes de tocar.

| Etapa | Arquivos (um turno pequeno) | Mudança pretendida | Risco de regressão | Cobertura/capturas após correção |
|---|---|---|---|---|
| 0 — decisão de fonte | Nenhum arquivo do jogo; obter master do autor ou decisão de fallback | Confirmar fonte vetorial/licença, acentos e símbolos. Escolher dinâmica rasterizada vs. MSDF com prova de 8–28 px. | Baixo código; alto risco visual/de licença se se reconstruir o lettering sem fonte original. | `capture_settings_font.gd`; comparar 8/10/12/14/16/20/28, PT/EN e fundo claro/escuro. |
| 1 — sistema comum | `scripts/ui/ui_helpers.gd` (ou helper novo `scripts/ui/ui_typography.gd`) | Roles, fonte compartilhada, símbolo determinístico, fit/line metrics/baseline e API de teste. Não alterar layouts ainda. | Médio: mudanças de Theme podem afetar toda a UI. | Novo `tests/test_typography.gd`; `tests/test_localizer.gd`; depois `smoke_main_menu`, `smoke_map_status`, `smoke_memory_screen`, `smoke_collection`, `smoke_tutorial_bubble`. |
| 2 — Settings | `scripts/ui/settings_ui.gd`, depois `scripts/ui/main_menu.gd` (separar em turnos) | Migrar title/rows/sound/display/footer para API comum; fit limitado e baseline óptico. Preservar 9-slice e textos de arte. | Médio: altura das linhas, versão, confirmações longas e espaço de portrait. | `capture_settings.gd`, `capture_sound_page.gd`, `capture_display_page.gd`, `capture_settings_font.gd`, `smoke_main_menu.gd`; capturar EN `Paisagem` no viewport portrait. |
| 3 — Level HUD e overlays | `scripts/ui/level_screen.gd` — pedir turno explícito antes de editar | Migrar HUD, poderes/decks, aro, ordem/rajada, balão fallback, pause, popups e painéis; corrigir combo pelo retângulo ótico da placa. | Alto: `level_screen.gd` concentra layouts, overlays, efeitos e fluxo; qualquer alteração pode encobrir carta/touch target ou texto. | `smoke_gust_invasion_ui.gd`, `smoke_locks_orders_ui.gd`, `smoke_tutorial_bubble.gd`, `smoke_board_pick_order.gd`, `capture_combo_plate.gd`, `capture_mascot_hints.gd`, `capture_result_panel.gd`, `capture_end_screens.gd`. |
| 4 — Memória | `scripts/ui/memory_screen.gd` — pedir turno explícito | Reusar os mesmos roles; elevar captions pequenas onde houver espaço; corrigir combo também aqui; manter cartas e área do herói. | Alto: grade muda com orientação/mesa e precisa preservar toque mínimo e safe area. | `smoke_memory_screen.gd`; `capture_memory.gd`; `capture_typo_memory_en.gd`; testar mesas 1 e 5 em 360×640, 360×800, 640×360 e 740×360. |
| 5 — mapa | `scripts/ui/level_select_map.gd` — pedir turno explícito | Aplicar fonte ao título, status, chips e lock hints; evitar corte de título; strings em arte não são alteradas. | Médio/alto: mapa é scroll/pan e as dicas não podem tapar nós/estrelas. | `smoke_map_status.gd`, `smoke_map_levels.gd`, `smoke_map_input.gd`, `capture_map_pin.gd`; PT/EN 360×640, 640×360. |
| 6 — Coleção/reveals | `collection_screen.gd` e `final_art_reveal.gd` somente após coordenar os edits existentes; `hero_card_reveal.gd` separado | Aplicar papéis a títulos, nomes, lore, badges e detalhes; reduzir microtexto através de reflow/space antes de reduzir a fonte. Textos em PNG permanecem intocados. | Alto: scroll/paginação, arte de carta, placas e safe area; há trabalho concorrente nos dois arquivos. | `smoke_collection.gd`, `smoke_collection_final_art.gd`, `smoke_final_art_pending.gd`, `smoke_hero_cards.gd`; `capture_collection_locked.gd`, captures de Hero Card/Final Art em PT/EN. |
| 7 — Help/tutorial/balões | `help_panel.gd`, `tutorial/how_to_play.gd`, `tutorial/tutorial_director.gd`, `speech_bubble.gd`, `mascot.gd` em arquivos separados | Converter escala de fonte, mínimos e baseline; preservar o guard contra overflow e o scroll de Help. | Médio: mudança de texto pode cobrir cartas, zona, gesto ou controles de tutorial. | `smoke_tutorial_bubble.gd`, `capture_how_to_play.gd`, `capture_mascot_hints.gd`; testar linhas longas PT/EN e todos os 4 viewports. |
| 8 — loading e resultados | `loading_screen.gd`, `result_panel.gd` em turnos separados | Decidir explicitamente se PirataOne é exceção intencional; aplicar roles aos resultados e tratar `New record!` com largura medida. | Baixo/médio para loading; médio em resultado por composição/tamanho de medalha. | `capture_loading.gd`, `capture_result_panel.gd`, `capture_end_screens.gd`. |
| 9 — assets com lettering | Nenhuma alteração por este agente; encaminhar lista ao dono de arte se necessário | Revisar variant PT/EN e escala da imagem inteira; não reescrever lettering em PNG. | Risco visual elevado e fora do escopo de tipografia em código. | Capturas menu/defeat/victory/reveal nos 4 viewports; aprovação de arte necessária. |

**Entrega desta fase:** somente auditoria, evidência e plano. Nenhuma etapa de correção foi iniciada.
