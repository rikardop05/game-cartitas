# Memória: pico da virada, rodada 2

## Método

Medição em janela real, Godot 4.7 Compatibility, RTX 5070. O harness mede `Time.get_ticks_usec()` entre `process_frame` por 1,5 s após o segundo toque, junto de `Performance.TIME_PROCESS`, draw calls e views em `UPDATE_ALWAYS`. Cada configuração percorre três pares determinísticos depois do aquecimento.

- 1920×1080, oversample 3: [perfil antes](instrumented/1920x1080/measurements.log) e [perfil final](after/1920x1080/final/measurements.log).
- 2960×1440, oversample 4 do Note9: [perfil antes](instrumented/2960x1440/measurements.log) e [perfil final](after/2960x1440/final/measurements.log).
- Os perfis detalhados, com eventos por etapa, ficam em [instrumented](instrumented/) e [after/2960x1440/profile](after/2960x1440/profile/).

O ensaio 2960×1440 reproduz a dimensão física e o fator de escala 4, mas continua usando a RTX 5070 do PC; não estima a taxa de GPU do Adreno 630. Nenhum APK ou aparelho foi usado.

## Antes e depois

Pico entre os três pares de cada janela. FPS médio é a mediana dos três pares; o pico de frame e `TIME_PROCESS` é o maior dos três.

| Janela | FPS médio | Pico de frame | `TIME_PROCESS` médio nas janelas | Pico `TIME_PROCESS` | Views `UPDATE_ALWAYS` máx. |
|---|---:|---:|---:|---:|---:|
| 1920×1080 antes | 60,1 | 17,80 ms | 13,02 ms | 16,93 ms | 2 |
| 1920×1080 depois | 60,1 | 17,75 ms | 3,03 ms | 8,90 ms | 2 |
| 2960×1440 antes, oversample 4 | 60,1 | 17,29 ms | 12,70 ms | 17,06 ms | 2 |
| 2960×1440 depois, oversample 4 | 60,1 | 16,82 ms | 3,67 ms | 4,85 ms | 2 |

O pool permaneceu com quatro views, duas de 256 px e duas de 512 px, MSAA 4×. Durante a virada ficam ativas até duas views; depois ficam zero. A leitura do pico de frame inclui a cadência de VSync; no código final, `TIME_PROCESS` caiu para 4,85 ms no ensaio de 2960×1440.

## Causa em três linhas

1. O pool já estava criado e não redimensionava na virada: eram sempre quatro views, com no máximo duas em `UPDATE_ALWAYS`.
2. `set_face` trocava texturas já carregadas, sem readback; cada lookup medido levou no máximo 0,03 ms, e não surgiu material novo durante o flip.
3. O custo era a geração repetida de duas malhas 65×65 por carta, até 12 gerações por par; cada malha levava 3,5–4,1 ms no PC instrumentado.

## Correção e custo

`Card3D` agora compartilha as malhas por assinatura de geometria, câmera, inclinação e estado da dobradiça. O `CardRender3D.prewarm_live_pool()` prepara os estados de dobradiça durante o loading. A fórmula e a animação permanecem iguais; a rampa de fração de grau reutiliza o estado mais próximo em passos de 0,005, com diferença subpixel.

Na amostra instrumentada de 2960×1440, a preparação dos estados da dobradiça levou 18,60 ms no PC. Durante a virada, as antigas gerações passaram a ser hits do cache de 0,03–0,16 ms. O perfil final sem hooks registrou pico de `TIME_PROCESS` de 4,85 ms e média de FPS de 60,1.

O primeiro `_build_materials()` frio levou 210,17 ms dentro da preparação inicial da primeira view; nenhuma construção de material ocorreu nos flips medidos. GDScript não expõe o tempo isolado de compilação interna do driver. O caminho da virada não chama `get_image()`, `get_data()` ou outro readback; o upload de textura é implícito no renderizador, e as texturas de face são percorridas no prewarm estático antes do jogo.

## A/B visual

Composites focados nas cartas, antes à esquerda e depois à direita:

| Fase | 1920×1080 | 1080×1920 |
|---|---|---|
| Início | [A/B](ab_cards_flip_start_1920x1080.png) | [A/B](ab_cards_flip_start_1080x1920.png) |
| Meio | [A/B](ab_cards_flip_mid_1920x1080.png) | [A/B](ab_cards_flip_mid_1080x1920.png) |
| Fim | [A/B](ab_cards_flip_end_1920x1080.png) | [A/B](ab_cards_flip_end_1080x1920.png) |

As capturas completas ficam em [1920×1080 antes](before/1920x1080/capture/) / [depois](after/1920x1080/capture/) e [1080×1920 antes](before/1080x1920/capture/) / [depois](after/1080x1920/capture/). A diferença absoluta média no recorte do tabuleiro (x=540–1690, y=120–1060 em paisagem; x=80–800, y=100–930 em retrato), normalizada por 255, foi:

| Resolução | Início | Meio | Fim |
|---|---:|---:|---:|
| 1920×1080 | 0,076% | 0,175% | 0,078% |
| 1080×1920 | 0,054% | 0,064% | 0,046% |

As diferenças restantes vêm do arredondamento subpixel da rampa de dobradiça. A virada no Note9 ainda precisa ser medida pela Forja; a janela 2960×1440 neste PC só confirma o comportamento do código e a ausência de picos de CPU equivalentes.

## Memória do cache de malhas

Perfis em janela real, Godot 4.7 Compatibility e oversample 3, medindo os arrays retidos de cada `ArrayMesh` em MiB. `engine_static_MiB` nos logs é o monitor geral de memória estática do Godot, não o PSS do Android. Os arquivos completos e deltas de identidade ficam em [cache_profile](cache_profile/).

| Janela | Após loading | Após 20 viradas | Após 40 viradas | Nível: loading → hover/reveal | Após 3 trocas de orientação |
|---|---:|---:|---:|---:|---:|
| 1920×1080 | 6 / 1,046 MiB | 8 / 1,395 MiB | 8 / 1,395 MiB | 8 / 1,395 MiB | 8 / 1,395 MiB |
| 1080×1920 | 6 / 1,046 MiB | 6 / 1,046 MiB | 6 / 1,046 MiB | 6 / 1,046 MiB | 6 / 1,046 MiB |

O limite de 8 MiB não foi alcançado e o cache estabilizou depois das primeiras viradas, então não apliquei LRU nem alterei a implementação aprovada. Na rodada paisagem, as primeiras 20 viradas acrescentaram duas variantes de dobradiça; nas 20 seguintes e nos passos de nível, hover, reveal e orientação, os deltas foram zero: nenhuma malha foi substituída, removida ou criada. Retrato não acrescentou variantes. Os números de MiB contam buffers de vértice, UV e índice; deixam de fora overhead pequeno dos recursos e das chaves do dicionário.

O harness reproduz as transições de face com `CardRender3D` ativo, alternando 20 cartas da mesa determinística da Memória e repetindo o lote mais uma vez para verificar estabilidade. As três trocas finais alternam janela paisagem/retrato e mantêm a mesma identidade das malhas em ambas as orientações.

## Verificações

- `run_card_3d_tests.gd`: 13 testes, 0 falhas.
- `run_memory_tests.gd`: 21 testes, 0 falhas.
- `smoke_memory_screen.gd`: passou.
