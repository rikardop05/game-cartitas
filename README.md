# Claw & Crown

Jogo de puzzle de cartas (combine 3 iguais) feito em Godot.

**Claw & Crown** é a marca exibida no menu: um logo pintado substitui o título em texto. O nome interno do projeto continua **Cartitas Infinity** (`project.godot`, assembly `CartitasInfinity` e o executável de build).

## Como rodar o jogo

### 1. Instale o Godot (se ainda não tiver)

- Baixe o **Godot 4.7** em https://godotengine.org/download/windows/.
  - O jogo é 100% GDScript e roda na versão padrão.
  - Para usar o addon **Godot-MCP** (`addons/godot_mcp`, integração com agentes de IA como o Claude Code), use a edição **.NET** (`Godot_v4.7-stable_mono_win64.exe`) com o .NET 8 SDK instalado. Na versão padrão o editor avisa que não consegue carregar esse plugin; o jogo e os testes funcionam normalmente.
- Descompacte o arquivo e abra o executável.

### 2. Abra o projeto

1. Na tela inicial do Godot, clique em **Importar**.
2. Selecione a pasta deste projeto (a pasta que contém o arquivo `project.godot`).
3. Clique em **Importar e Editar**.

### 3. Rode o jogo

- Pressione **F5** (ou o botão ▶ **Play** no canto superior direito).

Pronto! O jogo abre no menu; o botão **Jogar** abre o mapa do mundo, onde você escolhe o level.

## Como jogar (resumo rápido)

- Clique/tocar nas cartas **disponíveis** (coloridas) para enviá-las à **Clearing Zone**.
- Junte **3 cartas iguais** para removê-las automaticamente. A zona não tem título: as cartas ficam centralizadas dentro da madeira da barra comprida e os slots vazios não mostram placas quadradas.
- Cartas **escuras** estão bloqueadas por outras cartas em cima (quanto mais fundo na pilha, mais escuras).
- Use os dois **decks** (pilhas de cartas embaixo do tabuleiro) quando não houver jogada; as placas quadradas de madeira são a mesa de cada deck, com a carta por cima. Cada tipo aparece no máximo 2 vezes nos decks, então um deck nunca fecha trio sozinho.
- Poderes (painel de madeira vertical na paisagem e faixa horizontal no retrato, com um ícone por poder e o estoque "xN"):
  - **Hold** — guarda as 3 cartas mais antigas (da esquerda) na **Reserve**, liberando espaço. **Qualquer** carta da Reserve volta para a zona com um toque; com a zona cheia, ela pisca em vermelho e o herói avisa.
  - **Undo** — devolve a última carta ao tabuleiro/deck.
  - **Refresh** — **redistribui** o tabuleiro e os dois Support Decks: cada carta do tabuleiro mantém o seu id mas ganha outro slot (posição **e camada**, então pode subir ou descer de camada) e outro tipo, tirado do bolo de todas as cartas ainda em jogo (tabuleiro + os decks); os decks são reabastecidos com exatamente a mesma quantidade de cartas, e o total de cada tipo não muda. Clearing Zone e Reserve nunca são tocadas. A redistribuição usa o RNG da partida (mesma seed = mesmo resultado) e tenta até 16 arranjos para preferir um tabuleiro jogável (pelo menos uma carta livre e um trio alcançável). O Undo não reverte um Refresh (ele só devolve a última carta da zona, como antes).
- Vença limpando **todas** as cartas antes de encher a Clearing Zone. Se a zona encher e você não tiver Hold nem Undo para liberar espaço, o Level termina na hora.
- São **15 Levels** (45★ no total), com **27 a 198 cartas** no total (tabuleiro+decks). Cada tentativa gera um tabuleiro novo: a base preenche um grid e as camadas de cima ficam espalhadas em posições irregulares (sem fileiras), sempre com cartas livres e garantidamente solucionável com os decks e os poderes.
- A recompensa de um Level (ex.: +1 Hold) vem só na **primeira** vitória; rejogar serve para melhorar as estrelas.
- **Endless Mode** (libera ao vencer o último Level, hoje o 15; no mapa do mundo ele fica sobre o castelo): rodadas seguidas com dificuldade crescente, sem tempo limite. Cada carta combinada vale 10 pontos e cada rodada limpa dá um bônus de 100 × rodada. A partida usa um estoque de poderes próprio (2 Hold, 2 Undo, 1 Refresh, +1 poder a cada 3 rodadas) e não gasta o seu inventário. Seu recorde fica salvo.
- **Herói da fase:** em vez de um mascote único, cada Level tem um retrato de corpo inteiro — **L1** gato, **L2** lobo patrulheiro, **L3** javali, **L4** rato, **L5** coruja, **L6** sapo, **L7** cavaleiro, **L8** coelha, **L9** lobo cavaleiro; **L10** baleia capitã, **L11** pelicano detetive; **L12** gato mago, **L13** rinoceronte, **L14** sacer, **L15** fecha com o lobo cavaleiro (retrato existente). No Endless, os 9 heróis se revezam a cada rodada. O **L8** troca o retrato conforme o humor (4 expressões: pensando, sequência/feliz, escolha errada/preocupado e derrota/triste) e **todos os heróis com conjunto entregue** fazem o mesmo: cat, wolf_ranger, boar, mouse, owl, frog, knight, bunny, wolf_knight, cat_mage, rhino e sacer (whale e duck fazem parte da campanha). No L8 e no Endless a coelha mantém o rig de idle só enquanto o humor é idle; todos os heróis ativos têm um conjunto completo de expressões. As expressões são normalizadas pelo alpha bounding box para o personagem não pular nem mudar de tamanho, e a voz é sempre neutra ("hero"), sem nomes próprios.
- O herói diz a instrução no início de cada Level/rodada, dá dicas e reage às jogadas; ele fica sempre visível.
- **Estrelas ao vivo:** no topo, uma placa com 3 estrelas; a estrela "da vez" vai virando **pedra** conforme o tempo passa e, quando o tempo dela acaba, faz um **pluff** e fica de pedra; a primeira estrela fica sempre dourada (vencer vale ao menos 1★). A tela de resultado mostra a mesma placa com as estrelas conquistadas. Os limites seguem o tamanho do Level: **3★ até ~1,5 s por carta** e **2★ até ~2,6 s por carta** (tabuleiro + decks), contados em segundos inteiros como no relógio.
- Os Levels **10, 11, 14 e 15** têm **tempo limite** de **900 s** ou **1080 s** (contagem regressiva; L10/L14 900 s, L11/L15 1080 s); nos demais o cronômetro só conta para cima. O cronômetro pausa enquanto a ajuda (?) está aberta ou o jogo está em segundo plano.
- **Combinação:** ao fechar um trio, as três cartas piscam, somem e cada uma dispara seu próprio **burst + fumaça** pintados; as cartas da zona deslizam/pulam para os slots livres e têm sombra 3D sobre a madeira.
- **Som e música:** o menu toca *Beyond the Walls* em loop; a campanha e o Endless compartilham a faixa de jogo atual entre vitórias, derrotas, retries, troca de Level e rodadas Endless. As **8 faixas** de jogo (*Castle Eudora*, Magikal Dreamers, Dinasty Oro, Honor and Glory, Welcome my friends, The great journey, Sweet Tavern e The Goblin's Garden) são sorteadas em uma shuffle-bag: cada uma toca uma vez antes da próxima rodada do saco, sem repetir imediatamente na virada. A música só muda quando a faixa termina ou ao alternar menu↔jogo, com crossfade de 0,8 s; entre duas faixas de jogo a **próxima entra 4 s antes** do fim da atual, sobrepondo o fade-out (sem silêncio no meio, e nunca mais de 1/3 da faixa em faixas curtas); o saco restante e a última faixa são salvos entre sessões. O volume fica nas **Opções** na barra pintada `Bar_adjust` (arraste ou clique na canaleta; sem os botões “−”/“+”): o handle percorre só a cova interna e o ícone de som alterna mudo/último volume.
- **Configurações na partida:** a **engrenagem** ao lado do som pausa o relógio e abre idioma, orientação da tela e volume (barra pintada, arraste ou clique), sem perder a partida. O herói fica sempre visível. A janela do jogo é ajustada à área útil do monitor (9:16 no retrato, 16:9 na paisagem).
- **Sons dos poderes:** Hold e Undo mantêm o som de ativação de sempre; o **Refresh** toca dois sons ao mesmo tempo — a ativação (`power_activate.wav`) e um embaralhado de ~4 s (`refresh_shuffle.wav`, "dominós caindo") numa voz própria, que toca junto com a animação de redistribuir e é cortado com fade de 0,25 s (`Audio.end_refresh_sound`) quando a última carta pousa. Os ganhos ficam em `POWER_ACTIVATE_DB` e `REFRESH_SHUFFLE_DB` (o arquivo do embaralhado foi gravado ~23 dB mais baixo, por isso o ganho dele é positivo).

## Levels e cartas

| Level | Tabuleiro | Decks | Total | 3★ | 2★ | Limite |
|---|---|---|---|---|---|---|
| 1 | 15 | 12 | 27 | 45 s | 75 s | — |
| 2 | 30 | 12 | 42 | 65 s | 110 s | — |
| 3 | 36 | 12 | 48 | 75 s | 125 s | — |
| 4 | 45 | 12 | 57 | 90 s | 150 s | — |
| 5 | 60 | 18 | 78 | 120 s | 205 s | — |
| 6 | 69 | 18 | 87 | 135 s | 230 s | — |
| 7 | 81 | 24 | 105 | 160 s | 275 s | — |
| 8 | 81 | 24 | 105 | 160 s | 275 s | — |
| 9 | 126 | 24 | 150 | 225 s | 390 s | — |
| 10 | 132 | 24 | 156 | 235 s | 410 s | 900 s |
| 11 | 144 | 24 | 168 | 235 s | 440 s | 1080 s |
| 12 | 150 | 24 | 174 | 265 s | 455 s | — |
| 13 | 156 | 27 | 183 | 275 s | 480 s | — |
| 14 | 162 | 30 | 192 | 290 s | 500 s | 900 s |
| 15 | 168 | 30 | 198 | 300 s | 515 s | 1080 s |

Os decks de apoio têm no máximo **2 cartas de cada tipo** (teto de 30 cartas com os 15 tipos); todo tipo do deck também aparece no tabuleiro e o total board+deck por tipo é múltiplo de 3, então um deck nunca fecha trio sozinho. O tabuleiro vai de 15 a 168 cartas (grade até **14×7**, 4 camadas); os Levels 9–11 renderizam **28–29,5 px** e os Levels 12–15 **25,3 px** no retrato (mínimo de 24 px). O probe de geração usa orçamento de **4000 ms** (~1,7 s no total).

## Cartas

São **15 tipos** (`CardTypeRegistry`): `cat`, `mouse`, `boar`, `owl`, `wolf`, `duck`, `frog`, `whale`, `leaf`, `heart`, `gem`, `crystal`, `cat_mage`, `rhino`, `sacer`.

- Oito personagens têm **arte nova**: gato, rato, javali, coruja, lobo, pato, sapo e baleia.
- `leaf`, `heart` e `gem` também ganharam arte nova (elfa/arqueira, coelha paladina e coelha cavaleira).
- **Novos em L12–L15:** `cat_mage` (gato mago), `rhino` (rinoceronte) e `sacer` (sacer), todos com arte.
- `crystal` ainda usa o **placeholder** (cor + emoji) e será substituído pela arte final; os outros **14 tipos** têm face pintada.
- Cada face é recortada no limite duro da moldura e entregue num quadrado nativo de **882–957 px**, sem margem transparente; o jogo aplica mipmaps e filtro trilinear.

## Visual

- **Fonte de verdade visual:** `docs/visual-reference/` reúne as capturas aprovadas do menu (retrato e paisagem harbor/castle) e da tela do Level (retrato, paisagem e detalhe 2× do rodapé). Use essas imagens como referência antes de aceitar mudanças de layout ou arte.
- **Fundos:** o menu roda **6 cenas pintadas** (`assets/ui/menu_backgrounds/`), uma por sessão, com o índice salvo em `Game.settings["menu_bg_index"]`; a seleção de fases é o **mapa do mundo** pintado (`assets/ui/map/world_map.png`), com os Levels 1–15 jogáveis, 16–30 bloqueados e o Endless sobre o castelo. Nos Levels, campo nos **1–3**, cidade de outono nos **4–6** e **cenas próprias por Level de 7 a 15** (`assets/ui/backgrounds/level_NN.png` + `_portrait`); o **Endless usa a cena do L15**. O castelo antigo fica como fallback se um arquivo faltar.
- **Filtro dos fundos:** arte pintada com mipmaps e filtro linear; mais leve para manter a definição — menu com blur **0,30** e brilho **0,90**; gameplay com blur **0,60** e brilho **0,82** (saturação 0,95/0,90, tint 0,05/0,08 e vinheta 0,25/0,35).
- **Tamanhos de carta:** tabuleiro até **46 px** (lógico); Clearing Zone calculada pelo layout (**32–58 px**, 7 colunas na paisagem e 4 no retrato); Support Decks **42 px**; Reserve em grade que encolhe de **34 px** (paisagem) / **42 px** (retrato) até um mínimo de **18 px**, conforme a quantidade de cartas guardadas.
- **Janela do tabuleiro** com moldura de madeira pintada e 9-slice oversampled: no retrato usa o **frame vertical** (`panel_board_frame_portrait.png`) e na paisagem o frame v2 (`assets/ui/kit/v2/panel_board_frame.png`). O furo acompanha o tamanho do board, o oversample mantém a moldura nítida em 2× e o posicionamento nunca recorta cartas.
- **Layout responsivo:** stretch `canvas_items` + `aspect="expand"`, com a UI calculada em unidades de design pelo `LevelLayout` a partir do viewport lógico. Tamanhos suportados e capturados: **360×640, 360×780, 360×800, 480×640, 640×360, 780×360 e 640×480**.
- **Tela do Level (retrato):** topo com voltar/som à esquerda, logo e placa de estrelas no centro e ajuda/engrenagem à direita; board na parte superior; relógio logo abaixo; faixa de ação com **deck A**, os três **poderes lado a lado** (painel girado) e **deck B**; Clearing Zone em **4 colunas**; Reserve no rodapé. O herói fica atrás da UI.
- **Tela do Level (paisagem):** cabeçalho de **48 px**; board à esquerda/centro; painel de poderes vertical à direita; decks nos cantos inferiores; Reserve à esquerda e Clearing Zone de **7 colunas** no rodapé; herói na faixa livre à esquerda.
- **Queda e impacto das cartas:** o deal inicial, o pouso na Clearing Zone e o saque de deck terminam com squash, flash, anel, brilho verde, faíscas, motes e poeira (`CardImpactFx`, texturas geradas por `tools/gen_impact_textures.py`, nada externo).
- **Brilho e holo na janela da carta:** o reflexo do tabuleiro/deck e o foil holográfico da Clearing Zone ficam a **100% na moldura de metal** e a **30% na arte interna** (janela de pergaminho + personagem), o que dá o efeito de moldura à frente e personagem rebaixado. Máscara no `card_juice.gdshader` (`inner_rect`/`inner_strength`/`inner_feather`), ajustável em `JUICE_INNER_*` no topo de `level_screen.gd`; borda suave de 0,025 UV.
- **Tremor no Triple Match (combo):** cada trio resolvido sacode o conteúdo da tela (tabuleiro, Clearing Zone, decks, Reserve e HUD — o fundo e as telas de vitória/derrota/settings ficam parados) com o modelo de *trauma* (`scripts/ui/fx/screen_shake.gd`): deslocamento = `SHAKE_MAX_OFFSET_PX` (18 px) × trauma² × ruído suave, então um trio isolado é sutil (trauma 0,35 → ~2,2 px) e trios seguidos empilham até o teto `TRAUMA_CEILING` (0,6 → ~6,5 px por eixo e 0,7° de giro). A janela de combo é `COMBO_WINDOW_S` (2,5 s), o trauma decai a `TRAUMA_DECAY_PER_S` (1,4/s) e a escada é `COMBO_TRAUMA` [0,35 · 0,42 · 0,48 · 0,54 · 0,6]. O sinal `combo_changed(level)` (1 = trio único, 0 = combo expirou) já está pronto para os sons de combo futuros.
- **Clearing Zone e decks:** a barra comprida (`assets/ui/kit/v2/bar_zone.png`) e as mesas dos decks (`assets/ui/kit/v2/card_available_frame.png`) usam 9-slice oversampled; as cartas ficam dentro do vão de madeira, centradas, e a pilha fica sobre a mesa.
- **Menu (até 4 botões):** "Continuar" (quando há progresso), "Iniciar", "Opções" e "Sair", em placas v2. **Jogar/Iniciar abre o mapa do mundo**; o fundo do menu é uma das 6 cenas rotativas e o logo pintado (84 px na paisagem, 92 px no retrato) encosta no topo da placa. No retrato o board fica centralizado e sem herói em primeiro plano; na paisagem o board ancora à esquerda e, quando a cena não tem personagens próprios, dois heróis ocupam a metade direita, sem fade nas bordas. O menu tem parallax em três camadas e reflui ao redimensionar a janela.
- **Resultado e HUD:** a vitória usa `victory_board.png` com título PT/EN, a coelha comemorando, as estrelas 1–3 e o botão de tentar de novo; a derrota escurece a tela inteira e desenha o personagem grande atrás da janela de pedra. O relógio fica na prancha pintada `clock_plank.png` e o voltar usa a seta dourada `kit/v2/icon_back.png`.
- **Reserve:** campo de **pedra** pintado (`panel_reserve_field`), sem header/contador, alinhado à barra da Clearing Zone em paisagem e com as cartas centradas no vão.
- **Poderes:** painel de madeira (`panel_powers_board`) vertical na paisagem e girado em faixa horizontal no retrato, sempre com 9-slice oversampled, ícone e estoque de cada poder.

## Git LFS (capturas em docs/visual-reference)

As capturas PNG em `docs/visual-reference/**` vão para o Git LFS (regra no `.gitattributes`); `docs/` chegou a 125 MB com ~100 PNGs versionados. Como funciona:

- Só PNGs **novos ou alterados** a partir daqui viram ponteiros LFS. O histórico **não** foi reescrito (nada de `git lfs migrate`), então os ~104 PNGs antigos continuam como blobs normais até alguém regravá-los.
- Requisito por máquina: ter o `git-lfs` instalado e o filtro `filter.lfs` configurado (o instalador do Git for Windows já faz isso; em outra máquina, `git lfs install --skip-repo`, que só mexe na config global do usuário). **Não** rode `git lfs install` dentro do clone.
- Hooks: como o projeto usa `core.hooksPath=.githooks`, os hooks de `.git/hooks` não rodam. Por isso `.githooks/` traz o equivalente do LFS: `pre-push` (chama `git lfs pre-push` com o stdin original, **antes** de tudo, mesmo quando a bateria Godot é pulada; sem isso o push sobe só o ponteiro e o objeto LFS nunca chega ao remoto) e `post-checkout`, `post-commit`, `post-merge`. Todos toleram a ausência do git-lfs.
- Quem clonar sem o git-lfs vê arquivos de texto pequenos (ponteiros) no lugar dos PNGs novos; o jogo e os testes não dependem deles.
- Conferir: `git lfs ls-files` lista o que está em LFS; `git check-attr filter docs/visual-reference/hero_cards/x.png` confirma a regra.
- Para mover também o histórico antigo (opcional, reescreve commits, combinar com o time antes): `git lfs migrate import --include="docs/visual-reference/**/*.png"`.

## Como rodar os testes (opcional)

### Quando rodar cada camada

| Momento | O que rodar | Tempo |
|---|---|---|
| Mudança pequena (um valor, um texto, um ajuste visual) | `script-validate` do arquivo (MCP do Godot) + o teste da área, ex. `--script res://tests/test_audio.gd` | segundos |
| Fim de uma feature | `run_tests.gd` + os `smoke_*.gd` da área afetada | 1–3 min |
| Antes do push | a bateria completa — feita automaticamente pelo hook `pre-push` | ~10 min |

O hook fica em `.githooks/pre-push` (a bateria em si é o script compartilhado `tools/run_battery.sh`, o mesmo usado pelo CI: `run_tests`, todos os `tests/smoke_*.gd` por glob, regressões de HUD/tabuleiro e falha em qualquer linha `SCRIPT ERROR`) e é ativado uma vez por clone com `git config core.hooksPath .githooks`. Ele roda `run_tests.gd`, todos os `smoke_*.gd`, `repro_hud_bounds.gd`, `regression_board_layout.gd` e `probe_determinism.gd --compare` (este só quando existe um baseline local), e bloqueia o push se algo falhar. Pushes só de documentação pulam a bateria. O Godot usado é `$GODOT_BIN` ou `Godot/Godot_v4.7-stable_win64_console.exe`; para pular em emergência: `git push --no-verify` (ou `SKIP_GODOT_TESTS=1`).

### Rodando à mão

Abra o terminal (PowerShell) na pasta do projeto e rode os testes unitários:

```powershell
& "C:\caminho\para\Godot_v4.7-stable_win64_console.exe" --headless --path "E:\Cartitas" --script "res://tests/run_tests.gd"
```

O runner roda a suíte unitária completa, incluindo `test_level_boards.gd` e `test_board_scatter.gd` (tabuleiros gerados de todos os Levels e rodadas do Endless, incluindo o espalhamento das camadas de cima), `test_level_layout.gd` (layouts responsivos nos 7 tamanhos suportados), `test_card_art.gd` (arte das cartas em alta resolução com mipmaps), `test_star_thresholds.gd` (limites de estrelas por carta), `test_audio.gd` (faixas, mixagem e crossfade entre faixas de jogo), `test_backgrounds.gd` (fundos por Level/orientação), `test_mascot_heroes.gd` (heróis por fase e expressões do L8) e `test_mascot_lines.gd`. A verificação de referências de assets fica em `test_asset_references.gd`. Troque o caminho pelo executável `_console.exe` do seu Godot. O CI (`.github/workflows/ci.yml`) roda também estes scripts, do mesmo jeito (`--script res://tests/<nome>.gd`); o `smoke_mascot_heroes.gd` por enquanto é local:

| Script | O que verifica |
|---|---|
| `smoke_level.gd`, `smoke_main_menu.gd` | as cenas abrem sem erro |
| `smoke_endless.gd` | fluxo do Endless: rodada, pontos, rodada concluída, fim de partida e recorde |
| `smoke_rapid_taps.gd` | toques rápidos seguidos nunca se perdem; animações sobrepostas terminam com a zona correta |
| `smoke_help.gd` | a ajuda (?) cabe na tela nas duas orientações e sempre fecha |
| `smoke_reserve.gd` | toda carta da Reserve volta à zona com clique real; a jogada sem saída relatada é vencível |
| `smoke_stars.gd` | a estrela da vez vira pedra, faz pluff no tempo certo e a placa passa de 3★ a 1★; a primeira estrela fica dourada |
| `smoke_level_flow.gd` | fluxo do Level: o envelope real chega ao gerador (Level e cada Round do Endless), o botão de orientação avisa e reinicia o Level na nova geometria (e o Endless devolve o score ao início do Round), redimensionar a janela não regera o Board, o snapshot guarda a geometria |
| `smoke_settings.gd` | a engrenagem pausa o jogo e muda idioma, orientação e volume sem perder a partida; saves antigos semeados com `mascot=false` ainda mostram o herói |
| `smoke_mascot_heroes.gd` | herói por fase, expressões do L8 e fala neutra no balão |
| `smoke_bunny_rig.gd` | rig novo da coelha: cena carrega, Idle de 4 s toca, polígonos válidos e o L8 alterna rig (idle) ↔ expressões pintadas |
| `smoke_hero_cards_game.gd` | Hero Card só com 3★, uma vez por Level, sobrevive ao save e migra saves antigos |
| `smoke_hero_card_reveal.gd` | revelação da Hero Card: abre após 3★, toque pula, Continuar e Ver coleção; replay não reabre |
| `smoke_collection.gd` | Coleção: estados das cartas, detalhe marca como vista, Voltar e selo do botão do menu |
| `regression_board_layout.gd` | posições das cartas de todos os Levels em todas as resoluções (retrato, paisagem e desktop) |
| `probe_generation.gd` | tempo de geração e qualidade dos tabuleiros (validador, solucionável; orçamento 4000 ms) |
| `probe_portrait_envelopes.gd` | varredura dos 15 Levels em retrato 360×640 / 360×800 e paisagem 640×360 / 480×360: carta px, base, layers, free_ratio, solvável e tempo de geração (`-- --fast` = só os 2 envelopes canônicos, usado na bateria) |
| `test_board_envelope.gd` | `BoardEnvelope`: geometria derivada por envelope, carta mínima, assinatura e seed estáveis (roda dentro do `run_tests.gd`) |
| `repro_hud_bounds.gd` | HUD inteiro dentro da tela em 9 views de campanha e Endless, retrato e paisagem; no retrato confere o HUD de tela cheia, o rodapé e o logo |
| `repro_board_capture.gd` | tabuleiro da cena igual ao do gerador, em retrato (336×177) e paisagem (448×193) |

### Simular tela de celular no PC (opção de desenvolvedor)

No desktop o jogo encaixa a janela no maior 16:9 / 9:16 que cabe no monitor. Para simular o TAMANHO FÍSICO (polegadas) de um aparelho, passe um argumento de usuário depois de `--`:

| Argumento | Janela (área cliente, retrato, a 96 ppi) |
|---|---|
| `--window=250x545` | exatamente 250×545 px (largura × altura; qualquer tamanho, também pequenos) |
| `--window=phone20x9` | celular 6,5" 20:9 → 256×569 |
| `--window=phone19_5x9` | celular 6,1" 19,5:9 → 245×532 |
| `--window=phone16x9` | celular 5,5" 16:9 → 259×460 |
| `--window=tablet4x3` | tablet 10" 4:3 → 576×768 |
| `--window=<preset>:land` | o preset em paisagem (W e H trocados), ex. `phone20x9:land` = 569×256 |
| `--window=<preset>@110` ou `--ppi=110` | o mesmo preset para um monitor de 110 ppi (`@N` vale só para aquela janela; `--ppi` para todos) |

**Fórmula** (diagonal em polegadas, aspecto `w:h` em retrato): `largura = diag × ppi × w / √(w² + h²)` e `altura = diag × ppi × h / √(w² + h²)`. A tabela acima usa 96 ppi; use a densidade real do seu monitor: `ppi = √(largura_px² + altura_px²) / diagonal_pol` (27" 2560×1440 → 109; 24" 1920×1080 → 92). Ex.: `phone20x9` a 109 ppi = 291×646. O tamanho é em **pixels físicos** (`display/window/dpi/allow_hidpi` está ligado, padrão do Godot 4), então a escala do Windows (125%/150%) não muda a janela e não precisa de correção; medido num monitor 2560×1440 a 100%: `--window=phone20x9@109` → `window.size` 291×646, `screen_get_dpi` 96, `screen_get_scale` 1,0 (`tests/probe_dev_window_dpi.gd` repete essa medição).

A orientação vem do tamanho (largura > altura = paisagem) e vira a orientação das configurações; o botão de orientação do jogo troca W e H em vez de encaixar a janela. Sem o argumento, e no celular, nada muda.

- **Build de PC exportado:** `build/pc/` tem atalhos `Celular 6,5 20x9 retrato.cmd` / `paisagem.cmd`, `Celular 6,1 19,5x9 …`, `Celular 5,5 16x9 …` e `Tablet 10 4x3 …` (o número é a diagonal em polegadas), que chamam `ClawAndCrown.exe -- --window=…` por caminho relativo. `tools/export_pc.sh` recria todos a cada export (`build/` não é versionado), com `--ppi=109` (monitor 27" 2560×1440). Para outro monitor: `PC_PPI=92 tools/export_pc.sh` ou mude a variável `PC_PPI` no topo do script. A versão vem de `application/config/version` no `project.godot` (fonte única para PC e Android).
- **Linha de comando:** `ClawAndCrown.exe -- --window=phone20x9` ou `godot --path . -- --window=250x545`.
- **No editor:** em *Debug > Customize Run Instances…* marque *Enable Multiple Instances* e, em *Launch Arguments*, escreva `--window=phone20x9` (uma instância por tamanho). Desligue *Embed Game on Next Play* na aba **Game**, senão o jogo fica embutido e a janela não muda de tamanho.
- Teste: `tests/smoke_dev_window.gd` (parse do argumento, tamanho exato sem o encaixe automático, troca de W e H, celular ignora).

### Capturas de QA (visual)

As capturas abrem uma janela real e exigem GPU; rode **sem** `--headless`:

```powershell
& "C:\caminho\para\Godot_v4.7-stable_win64_console.exe" --path "E:\Cartitas" --script "res://tests/qa_visual_capture.gd"
& "C:\caminho\para\Godot_v4.7-stable_win64_console.exe" --path "E:\Cartitas" --script "res://tests/qa_responsive_capture.gd"
& "C:\caminho\para\Godot_v4.7-stable_win64_console.exe" --path "E:\Cartitas" --script "res://tests/qa_card_hd_capture.gd"
& "C:\caminho\para\Godot_v4.7-stable_win64_console.exe" --path "E:\Cartitas" --script "res://tests/qa_defeat_capture.gd"
& "C:\caminho\para\Godot_v4.7-stable_win64_console.exe" --path "E:\Cartitas" --script "res://tests/qa_settings_capture.gd"
```

Os PNGs vão para `user://qa_shots` (no Windows, `%APPDATA%\Godot\app_userdata\Cartitas Infinity\qa_shots`); cada script imprime o caminho absoluto no final. `qa_responsive_capture.gd` cobre os 7 tamanhos suportados, menu, Level 6, crops 2× dos painéis e as variantes harbor/castle; `qa_visual_capture.gd` captura menu/Level em 2×. As capturas aprovadas ficam em `docs/visual-reference/`.

## Estrutura do projeto

| Pasta        | O que contém                          |
|--------------|---------------------------------------|
| `scenes/`    | Cenas (menu principal e tela do level) |
| `scripts/core/` | Lógica do jogo (sem UI); inclui `audio_manager.gd` |
| `scripts/ui/`   | Interface, menu, heróis (`hero_roster.gd`) e layout responsivo (`level_layout.gd`) |
| `levels/`    | Arquivos JSON que definem os níveis   |
| `assets/`    | Cartas (`cards/`, 882–957 px nativos), heróis (`ui/heroes/`), logo (`ui/branding/`), FX (`ui/fx/`), ícones, kit de UI, fundos e músicas (`audio/music/`) |
| `tests/`     | Testes automatizados                  |
| `docs/`      | Spec, ADRs, guias de arte, `visual-reference/` (fonte de verdade visual) e `CHANGELOG.md` |
| `addons/godot_mcp/` | Addon Godot-MCP (C#, só no editor .NET) |
