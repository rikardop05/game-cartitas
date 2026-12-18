# Loading: por que a animação do personagem trava

Data: 2026-12-16. Só investigação: nada foi corrigido.

## Resumo

Durante o loading de um Level, a animação do personagem avança **34 frames em 14,6 s** (o
esperado a 10 fps seria 146): **23% dos frames**, com um congelamento contínuo de até **4,77 s**.
O tempo total da tela foi de 14,6 s, dos quais **13,2 s** estão em apenas **18 frames acima de
50 ms**. A causa dominante é o prewarm das 16 faces 3D do `CardRender3D`, que custa ~550 ms de
main thread por face, seguido de um frame único de 3,67 s dentro do prewarm do `LevelScreen` e
de 1,09 s no `add_child` do `LevelScreen`. O carregamento em thread (`load_threaded_get`) não
aparece como bloqueio.

## Ambiente e método

- PC Windows, Godot 4.7 stable, renderer **gl_compatibility**, NVIDIA RTX 5070.
- Janela **2560x1440** (`UiHelpers.ui_oversample()` = 4,0): o save real abre em borderless
  2560x1440. Num celular o oversample é outro, mas o custo dominante é por face, não por pixel.
- Level 8, `LevelLoader.deterministic = true`, save descartável.
- `LoadingScreen._test_minimum_seconds = 0.1`: o mínimo de 4 s (um timer, não um bloqueio) fica
  fora da janela medida.
- Script: `tests/profile_loading_stall.gd` (amostra por frame `Time.get_ticks_usec`, o
  `frame_index` da animação e a etapa do `_load_target`). Para medir a etapa, o
  `loading_screen.gd` recebeu marcas temporárias (`_profile_mark`) em cada passo; as marcas
  foram **removidas** ao fim (o `git diff` de `loading_screen.gd` só mostra o bloco
  `CardRender3D` que já existia).
- Reproduzir (com janela, pois render e upload importam):
  `Godot/Godot_v4.7-stable_win64_console.exe --path . --script res://tests/profile_loading_stall.gd -- docs/qa/perf/loading_stall`
- Log bruto: `docs/qa/perf/loading_stall/profile_loading_stall.log`.

## Linha do tempo - loading do Level

| etapa | t (ms) | duração | bloqueios > 50 ms |
| --- | --- | --- | --- |
| troca de cena + `_ready` da tela (fatiar sheet, mipmaps, texto) | 0 -> 39 | 39 ms | 1 frame de 68 ms (inclui a troca) |
| `load_threaded_request` + espera + `load_threaded_get` | 68 -> 1301 | 1233 ms | **nenhum** (pior frame 11,5 ms) |
| `_prewarm_scene(LevelScreen)`: instantiate + `add_child` | 1301 -> 2378 | 1077 ms | 1 frame de 1095 ms |
| espera do prewarm do LevelScreen | 2378 -> 5481 | 3103 ms | 1 frame de 3672 ms (começa aqui e termina já no card prewarm) |
| `CardRender3D.prewarm_start` + espera das 16 faces | 5481 -> 13847 | 8366 ms | **14 frames de ~550 ms** |
| `prewarm_live_pool` | 13847 -> 14455 | 608 ms | 1 frame de 564 ms |
| handover + fade | 14455 -> 14631 | 176 ms | nenhum |

A leitura do `load_threaded_get` foi barata; o que pesa é prewarm.

## Piores bloqueios por etapa (Level)

| etapa | frames | máximo | total da etapa | frames > 50 ms | soma dos stalls |
| --- | --- | --- | --- | --- | --- |
| `card_prewarm_wait` (16 faces 3D) | 14 | 612,8 ms | 7778 ms | 14 | 7778 ms |
| `prewarm_wait` (trabalho do LevelScreen) | 1 | 3672,3 ms | 3672 ms | 1 | 3672 ms |
| `prewarm_add_child` (`_ready` do LevelScreen) | 1 | 1094,7 ms | 1095 ms | 1 | 1095 ms |
| `card_pool` (`prewarm_live_pool`) | 5 | 564,4 ms | 649 ms | 1 | 564 ms |
| `ready_begin` (troca de cena + `_ready`) | 1 | 68,2 ms | 68 ms | 1 | 68 ms |
| `threaded_wait` | 148 | 11,5 ms | 1233 ms | 0 | 0 ms |
| `fade` | 12 | 43,7 ms | 135 ms | 0 | 0 ms |

## Hipóteses

### a) Thread principal bloqueado em passos longos - CONFIRMADA

- `prewarm_add_child`: 1094,7 ms num frame (o `add_child` do LevelScreen roda o `_ready` pesado).
- `prewarm_wait`: um frame de 3672,3 ms com `process` = 3672,2 ms, ou seja, praticamente todo o
  tempo foi CPU de main thread dentro do prewarm do LevelScreen (não espera de GPU/IO).
- `card_prewarm_wait`: 14 frames seguidos de ~531 a 613 ms, todos com `process` igual ao frame
  (548 ms de média): main thread ocupada, sem rodar o `_process` da animação.
- `prewarm_live_pool`: 564 ms num frame.
- `load_threaded_get`: **NÃO** é bloqueio aqui (pior frame da etapa 11,5 ms).

### b) Upload de texturas em thread no main thread (gl_compatibility) - PARCIALMENTE CONFIRMADA

- Durante o carregamento em thread não houve stall (pior frame 11,5 ms), então a fase de
  `load_threaded_get` do Level não evidencia upload pesado.
- O que se mede é: ~550 ms de CPU por face 3D no prewarm. Sob gl_compatibility isso é compatível
  com upload main-thread das camadas 1914x1914 de cada face mais `get_image()` (readback da GPU)
  e `generate_mipmaps()` na CPU. Não dá para separar upload de readback/mipmaps sem instrumentar
  `CardRender3D` (arquivo do Granito, fora do escopo desta investigação).

### c) Forma de avanço da animação - CONFIRMADA (fator agravante)

`_process` faz `_frame_elapsed += delta` e, quando passa de 0,1 s, avança **um** frame e descarta
o resto com `fmod`. Como o `_process` só roda em frames renderizados:

- ratio medido: 34 trocas contra 146 esperadas (0,23);
- nos 14 frames de ~550 ms o `frame_index` avança 1 por frame (visível no log: 3, 4, 5, 0, 1...),
  em vez de ~5;
- maior intervalo sem trocar de frame: 4767 ms.

Mesmo com o jogo rodando liso a animação fica presa a 10 fps de *frames renderizados*, e qualquer
stall de mais de 100 ms perde frames em vez de recuperá-los.

## Loading do Menu (comparação)

- 28 frames, 543 ms, pior frame 241,6 ms, 2 stalls (63 ms na troca de cena e 242 ms no
  `add_child` do MainMenu); animação com ratio 0,74.
- **Ressalva**: o menu rodou depois do Level, com as 16 faces 3D já em cache. O primeiro loading
  de uma sessão (menu ou Level) é quem paga o prewarm das faces.

## Propostas de correção (não aplicadas)

1. **Prewarm das faces 3D (maior ganho: 7,8 s em 14 frames + 0,56 s do pool).**
   Fatiar o trabalho por orçamento de frame (ex.: parar quando o frame passar de 8 ms) em vez de
   uma face por frame sem teto; adiar o prewarm para depois da primeira tela visível ou fazê-lo
   no menu; reduzir o custo por face: importar as camadas comprimidas com mipmaps (Onix), evitar
   `get_image()`/`generate_mipmaps()` na CPU, ou reaproveitar um único Card3D para as 16 faces.
   Medir de novo com o mesmo script.
2. **Frame de 3,67 s do prewarm do LevelScreen.**
   Identificar o passo único (sombra da Zona, 4 views) e quebrá-lo em etapas orçadas entre
   frames; o perfil mostra que ele é 100% CPU de main thread num único frame.
3. **`add_child` do LevelScreen (1,09 s).**
   Mesma estratégia: adiar o trabalho pesado do `_ready` para passos orçados depois do primeiro frame.
4. **`prewarm_live_pool` (0,56 s).**
   Criar uma view por frame com orçamento, ou só quando o primeiro hover/flip precisar.
5. **Animação (fator c).**
   Derivar o frame do tempo decorrido, sem descartar o excedente:
   `frame_index = int(_elapsed / FRAME_SECONDS) % _frame_textures.size()`. Assim, ao sair de um
   stall, a animação retoma no frame certo em vez de ficar defasada; opcionalmente trocar o
   par TextureRect por `AnimatedSprite2D` ou animação por shader.
6. **`_ready` da tela (68 ms).**
   Cachear os 6 frames fatiados entre displays (static) e deixar mipmaps para o import.
