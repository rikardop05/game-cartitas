# CPU extra da Clearing Zone com 6 cartas

Investigação no PC (RTX 5070, Godot 4.7 Compatibility), nível 8, sonda `tests/profile_zone_cpu.gd`.
Cada estado amostra 5 s: `Performance.TIME_PROCESS`, contagem de nós, órfãos e (em janela) draw
calls e objetos do frame. A instrumentação temporária do `level_screen.gd`/`mascot.gd` mediu cada
chamada do `_process` com `Time.get_ticks_usec` e foi removida no fim.

## Contexto do Note9 (docs/qa/perf/note9)

Zona com 6 cartas: `TIME_PROCESS` de 36,5 ms contra 23,8 ms do tabuleiro parado; 1% low de 19,6
contra 34 fps; draw calls 191 contra 188.

## Tabela por estado

Headless (sem render, draw calls não se aplicam):

| Estado | fps | TIME_PROCESS médio | pico | nós | órfãos |
|---|---:|---:|---:|---:|---:|
| Zona 0 | 144,9 | 0,89 a 1,11 ms | 1,7 ms | 478 | 0 |
| Zona 3 | 144,9 | 0,77 a 1,36 ms | 3,6 ms | 473 | 0 |
| Zona 6 | 144,9 | 3,3 a 5,5 ms | 23,4 ms | 467 | 0 |

Janela real 1920x1080:

| Estado | fps | TIME_PROCESS médio | pico | draw calls | objetos no frame | nós | órfãos |
|---|---:|---:|---:|---:|---:|---:|---:|
| Zona 0 | 165,1 | 6,57 ms | 9,4 ms | 180,0 | 343,7 | 487 | 0 |
| Zona 3 | 165,1 | 24,69 ms | 92,0 ms | 182,7 | 331,7 | 483 | 0 |
| Zona 6 | 165,1 | 18,13 ms | 93,0 ms | 175,1 | 321,1 | 477 | 0 |

- A média da Zona 6 varia entre execuções (3,3 a 5,5 ms headless; 18,1 ms em janela), mas o pico (92 a 93 ms) e o excedente sobre a Zona 0 (cerca de +2,5 ms headless, estável em 5 execuções) se repetem.
- O excedente se concentra logo depois das cartas caírem e DECAI: medida 8 s depois, a mesma cena fica em 0,6 a 0,8 ms headless e 6,1 ms em janela, igual à Zona 0. Portanto é animação de entrada das 6 cartas, não custo por frame permanente.
- Draw calls quase não mudam (180 → 175 a 183), igual ao Note9 (188 → 191). Não há crescimento de nós nem nós órfãos; a contagem até cai (cartas do tabuleiro vão para a Zona).

## As 5 funções mais caras medidas no _process (janela, Zona 6)

| Função | Custo médio por frame | Pior frame | Proposta de correção (não aplicada) |
|---|---:|---:|---|
| `_hint_tick` | 0,067 ms | 0,14 ms | Sai cedo quando não há dica possível (sem timer ativo e sem bolha pendente) e guarda o estado num campo; hoje roda todo frame. |
| `_update_rim_hints` | 0,047 ms | 0,46 ms | Guardar o último estado aplicado e só reescrever quando algo muda (contagem de estrelas, tempo, cartas), em vez de recalcular por frame. |
| `_update_live_stars` | 0,009 ms | 0,06 ms | Só atualizar quando o número de estrelas ou o relógio exibido muda. |
| `_update_gyro_card_material` | 0,004 ms | 0,01 ms | Retornar imediatamente quando não há views compartilhadas do giroscópio (caso comum em desktop). |
| `mascot._process` | 0,002 ms | 0,34 ms | Nada a fazer: já ficou barato com o rig persistente (ver docs/qa/perf/mascot). |

O total do `_process` do level_screen ficou em 0,142 ms médios: juntas essas funções NÃO explicam os 2,5 a 18 ms extras.

## Onde o custo realmente está

- É o lado do motor, não o GDScript: nas janelas logo após preencher a Zona, `TIME_PROCESS` sobe com picos de 92 ms e depois volta ao patamar da Zona 0.
- Os 6 materiais `ShaderMaterial` (card_juice) das cartas da Zona foram o único grupo cuja remoção, em uma das execuções, derrubou o tempo (2,35 para 0,73 ms); em outras execuções a mesma troca não mudou nada, porque a janela já pegava o custo decaído. Fica como suspeito principal, não como prova.
- Proposta para o custo de entrada (não aplicada): animar as 6 cartas com um único Tween/AnimationPlayer compartilhado (em vez de tweens por carta), pré-aquecer os materiais no carregamento e evitar reatribuir material por carta durante a entrada.

## Limitações

- `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` e `RENDER_TOTAL_OBJECTS_IN_FRAME` são zero em headless (por isso a tabela em janela).
- `TIME_PROCESS` apresentou deriva entre execuções da mesma cena; por isso as conclusões usam o delta contra a Zona 0 e a comparação pós-acomodação, não valores absolutos isolados.

## Prova antiga (medida com TIME_PROCESS - NÃO CONFIÁVEL)

> Esta seção usou `Performance.TIME_PROCESS`, que contradiz o fps medido (165 fps com 18 a 24 ms de média e mediana de 97 ms num enchimento: seriam ~10 fps). Os números ficam como registro histórico; a prova válida está em `## Prova (intervalos reais entre frames)`.

Mesma sonda (`tests/profile_zone_cpu.gd`), janela 1920x1080, nível 8. Cada enchimento leva a Zona a 6 cartas e amostra o TIME_PROCESS de cada frame durante o enchimento mais 2 s.

### Ciclo de 3 enchimentos na mesma sessão

| Enchimento | TIME_PROCESS médio | Mediana | Pior frame |
|---|---:|---:|---:|
| 1 | 71,44 ms | 97,37 ms | 98,68 ms |
| 2 | 30,19 ms | 6,52 ms | 96,78 ms |
| 3 | 30,24 ms | 6,47 ms | 104,54 ms |

- A mediana do primeiro enchimento é cerca de 15 vezes a dos seguintes: existe um custo ÚNICO no primeiro desenho das cartas da Zona, compatível com a compilação do shader/pipeline no gl_compatibility (que compila no primeiro uso).
- O PIOR frame (~100 ms) se repete em todos os enchimentos: esse pico não é o custo único e segue sem atribuição.
- Algumas execuções do A/B não conseguiram encher a Zona (estado da distribuição) e foram descartadas.

### A/B: pré-aquecer o JUICE_SHADER com os parâmetros da Zona no carregamento

Um TextureRect com ShaderMaterial do JUICE_SHADER (ZONE_JUICE_FOV, ZONE_SWAY_DEG, ZONE_HOLO, inner_rect...) desenhado por 1 frame e liberado.

| Configuração | Mediana do primeiro enchimento (execuções válidas) |
|---|---:|
| Sem pré-aquecimento | 97,37 / 101,68 / 97,12 / 99,06 ms |
| Com pré-aquecimento | 96,15 / 19,61 / 20,04 ms |

- O pré-aquecimento elimina a maior parte do custo sustentado em 2 de 3 execuções, mas uma continuou em 96 ms, e o pico de ~100 ms por enchimento não desapareceu em nenhuma.
- Critério combinado: só aplicar se resolvesse. Como o pico (o que o jogador sente) persiste, o A/B foi removido do código e nada foi aplicado em `level_screen.gd`.

### Conclusão

- Provado: o custo extra sustentado da Zona é um custo único do primeiro desenho das cartas da Zona (mediana 97 ms no primeiro enchimento contra 6,5 ms nos seguintes da mesma sessão), consistente com compilação de shader no primeiro uso.
- Não provado: o pico recorrente de ~100 ms em cada enchimento.

## Prova (intervalos reais entre frames)

`Time.get_ticks_usec` entre sinais `process_frame`, sem limite de frame: o projeto define `run/max_fps=60` e o teste zera (`Engine.max_fps = 0`); vsync 0 na janela. Janela 1920x1080, nível 8, 6 cartas por enchimento.

### Ciclo de 3 enchimentos

| Enchimento | Frames | Mediana | p95 | Pior frame | > 25 ms | > 50 ms | `_on_card` (ms) |
|---|---:|---:|---:|---:|---:|---:|---|
| 1 | 1181 | 6,1 | 6,2 | 102,3 | 6 | 6 | 100,3 98,3 95,8 93,8 96,2 93,8 |
| 2 | 1180 | 6,1 | 6,2 | 100,9 | 2 | 2 | 3,6 2,9 92,9 98,2 2,8 3,0 |
| 3 | 1178 | 6,1 | 6,2 | 95,0 | 1 | 1 | 2,7 3,0 2,9 92,6 3,1 2,7 |

- O pico é REAL: 95 a 111 ms, sempre dentro de uma chamada síncrona de `_on_card`.
- No primeiro enchimento as seis seleções são lentas; nos seguintes só uma ou duas.

### Onde o pico cai (instrumentação temporária de `_on_card`, removida no fim)

| Etapa | Total nos 3 enchimentos | Pior chamada |
|---|---:|---:|
| `_hints_note`, `_settle_deal_card`, `_source_and_snapshot`, `controller_select` | ~1 ms | 0,2 ms |
| `_play_effect` | 1,6 ms | 1,4 ms |
| `_apply_move` | 595 ms | 103 ms |
| ... `render()` dentro de `_apply_move` | 593 ms | 103 ms |

Praticamente todo o pico é o `render()` chamado dentro de `_apply_move` (re-layout completo do tabuleiro); o resto do `_on_card` soma menos de 2 ms.

### A/B do pré-aquecimento do JUICE_SHADER (frames reais)

| Configuração | Pior frame do 1º enchimento | Frames > 50 ms | `_on_card` (ms) |
|---|---:|---:|---|
| Sem pré-aquecimento | 105,3 | 6 | 97,6 94,1 96,4 93,0 102,6 93,1 |
| Com pré-aquecimento | 102,5 | 6 | 97,7 97,9 95,9 97,3 98,8 99,8 |

Sem diferença: não é o shader do juice. A hipótese de compilação de shader fica descartada para o pico.

### Conclusão

- Medido: o pico (~95 a 110 ms) existe de verdade e está em `render()` dentro de `_apply_move`; o primeiro enchimento paga mais chamadas lentas que os seguintes.
- Ainda não atribuído dentro do `render()`: qual parte dele (criação de nós/materiais da Zona, texturas 3D estáticas por face, sombra, etc.) domina o pico.

## Atribuição dentro do render

Instrumentação temporária por blocos do `render()` e por partes do bloco da Zona (removida no fim, `level_screen.gd` e `ui_helpers.gd` conferidos com git diff).

### Preparação como no jogo

Antes de medir, rodei `CardRender3D.prewarm_all()` (168 ms) como a tela de loading faz. O pico NÃO muda: pior frame 131 ms contra 102 sem o prewarm, e o primeiro enchimento segue com as seis seleções lentas. Portanto não são as faces 3D sem cache.

### Blocos do render (soma dos 3 enchimentos)

| Bloco | Total | Pior chamada |
|---|---:|---:|
| layout | 0,6 ms | 0,1 ms |
| board_sync | 11,1 ms | 2,6 ms |
| zone_sync | 551,7 ms | 96,2 ms |
| reserve | 0,1 ms | 0,0 ms |
| hud_and_mascot | 2,9 ms | 1,0 ms |

Dentro de `zone_sync`:

| Parte | Total | Pior |
|---|---:|---:|
| `_make_card_display` | 548,3 ms | 93,8 ms |
| `_apply_zone_juice` | 1,8 ms | 1,4 ms |
| `_sync_zone_juice`, posicionamento, `SORT_CHILDREN` | ~1 ms | 0,2 ms |

Texturas: nenhuma carga acima de 3 ms durante os enchimentos (o log temporário do `UiHelpers.hires_texture` registrou só 15 µs de `hero_bunny_bad_choice.png`).

### Causa

`_make_card_display` → `_make_card_rect` chama `UiHelpers.shadow_texture(card_tex, 3.4, 0.62)` para cada carta nova da Zona, e esse blur de alfa custa ~90 ms por face nova. O `_prewarm_level_shadows` (linha ~829) aquece as três variantes de sombra dos tipos do tabuleiro, mas roda no `_ready`, quando a arte da carta ainda pode ser o PNG achatado (o render 3D estático é assíncrono); o cache da sombra é chaveado pelo `resource_path` da textura ou, quando ele é vazio (ImageTexture do render), pelo id de instância. Quando a Zona desenha, a arte já é outra instância, o cache não acerta e o blur é refeito.

### Proposta de correção (não aplicada)

1. `UiHelpers.shadow_texture`: chavear pela face da carta (a textura estática carrega a meta `card_face`) em vez do id de instância, para a sombra de cada face ser computada uma vez só.
2. `level_screen`: aquecer a sombra da Zona (3.4, 0.62) quando a textura estática da face ficar pronta (`CardRender3D.static_ready`), e não apenas no `_ready`.
3. Opcional: reaproveitar o nó de display da Zona por face em vez de recriar por id de carta.

## Correção aplicada

### 1) Blur mais barato (`UiHelpers.shadow_texture` / `_blur_alpha`)

- O alfa é lido uma vez com `get_data()` num `PackedByteArray`, o box blur usa janela deslizante (uma soma e uma subtração por pixel, custo independente do raio) e a saída é montada com `Image.create_from_data`.
- Equivalência provada em `tests/test_shadow_blur.gd`, que mantém o algoritmo antigo como referência: 16 faces x 3 variantes (1.5/0.30, 2.4/0.42, 3.4/0.62), **diferença máxima de canal 1/255** nos 48 casos.
- Custo por sombra (face cat): 1.5/0.30 de 65,1 para 38,1 ms; 2.4/0.42 de 90,2 para 37,4 ms; 3.4/0.62 de 92,9 para 37,3 ms (cerca de 2x, agora igual para os três raios).

### 2) Sombra calculada uma vez na textura que o jogo usa

- Descoberta: no `_prewarm_level_shadows` do `_ready`, `UiHelpers.card_texture` ainda devolvia o PNG achatado (o render 3D é assíncrono); a Zona depois recebe a ImageTexture do render, então o cache da sombra errava e recalculava ~90 ms por face.
- Correção aplicada de fato em `loading_screen._load_target`: as faces do CardRender3D (prewarm_start, espera do prewarm_done e prewarm_live_pool) vêm ANTES do `_prewarm_scene`, para nível e menu. O `_prewarm_level_shadows` passa a chavear as sombras nas mesmas instâncias que o jogo desenha.
- `_prewarm_level_shadows` agora é assíncrono e cede o frame quando passa de ~12 ms (o `_ready` faz `await` nele, então `prewarm_complete` só vem depois), espalhando as ~1,4 s de sombras pela animação do loading.
- `SHADOW_CACHE_LIMIT` subiu de 48 para 72. Um nível aquece 42 sombras no fluxo real (14 faces x 3 variantes; medido no cache após o loading), e nenhuma sombra nova é criada durante a partida (o cache ficou em 42 nos três enchimentos da Zona). Cada sombra é uma textura de até 256x256 RGBA8 (~256 KB): 42 em uso ~10,5 MB e o teto de 72 ~18 MB.
- Loading com `tests/profile_loading_stall.gd` (sem edição), antes e depois: total 3732 para 3829 ms, p95 16,7 para 40,4 ms, pior frame 1433 para 571 ms, stall total 2209 para 1186 ms, razão de frames de animação 0,46 para 0,78. O total não caiu (o mesmo trabalho de prewarm), mas a animação não congela mais por 1,4 s.
- Zona pelo fluxo REAL do loading (modo loading do `profile_zone_cpu.gd`, sem prewarm extra no teste), 1920x1080: pior frame do 1º enchimento 18,4 ms; frames acima de 50 ms 0; `_on_card` por seleção 5,2 2,7 3,1 2,6 3,4 3,0 ms. Antes (mesmo fluxo, sombra chaveada no PNG achatado) o pior frame era 56,5 ms e as seleções custavam 47,0 40,4 46,8 40,7 52,1 43,2 ms.
- Risco residual: com 42 entradas usadas e teto 72 há 30 de folga; se novas sombras forem criadas antes da Zona em outra tela, o LRU pode despejar as da Zona. Mitigação futura: reaquecer em `CardRender3D.static_ready`.

### 3) Capturas A/B

`docs/qa/perf/zone_cpu/fix/`: `zone6_before_<tag>.png`, `zone6_after_<tag>.png` e `zone6_diff_<tag>.png` (diferença absoluta ampliada 4x) para 1920x1080 e 1080x1920. A diferença média é de 0,7 a 1,2 níveis (fase das animações e do voo entre as duas execuções); a sombra em si é idêntica, como o teste de 1/255 prova.
