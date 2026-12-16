# Máscaras de papel pré-geradas

`tools/bake_paper_masks.gd` salva cada PNG chamando diretamente o fallback de runtime `_build_paper_mask`. No jogo, `CardRender3D.paper_mask_texture` carrega esse PNG; se o arquivo ou recurso importado faltar, continua usando o cálculo original.

## Verificação das máscaras

O teste comparou o recurso importado com uma nova execução do algoritmo de runtime, pixel a pixel em RGBA8. **16 de 16 faces passaram: 0 pixels diferentes e delta máximo 0.** Detalhes em [mask_pixel_diff.csv](mask_pixel_diff.csv). Os 16 `.import` usam `compress/mode=0` e `mipmaps/generate=true`.

## Zona com foil de papel

Capturas de seis cartas com `TIME` congelado em 1,25 s, foil de papel em 1,00 e sway de 4° com a mesma fase determinística nos dois lados. Cada folha tem três painéis: fallback de runtime, máscara bakeada e diferença absoluta ampliada 12×. As cartas são recortes 2×.

| Janela | A/B com diferença |
| --- | --- |
| 1920×1080 | [zona antes / depois / diff](zone_ab_diff_1920x1080.png) |
| 1080×1920 | [zona antes / depois / diff](zone_ab_diff_1080x1920.png) |

| Resolução | Diff RGB médio | Pixels alterados |
| --- | ---: | ---: |
| 1920×1080 | 0,000000% | 0 |
| 1080×1920 | 0,000243% | 912 |

Os pares sem composição estão em [landscape antes](zone_before_1920x1080.png), [landscape depois](zone_after_1920x1080.png), [portrait antes](zone_before_1080x1920.png) e [portrait depois](zone_after_1080x1920.png). A planilha do diff contém a métrica completa: [landscape](zone_ab_diff_1920x1080.csv), [portrait](zone_ab_diff_1080x1920.csv).

## Perfil de loading

Godot 4.7, PC Windows, RTX 5070, `gl_compatibility`, janela de medição 2560×1440. O perfil ponta a ponta foi executado com `tests/profile_loading_stall.gd`; os tempos individuais das 16 renderizações foram amostrados separadamente pelo sinal `CardRender3D.static_ready`, sem alterar o script da Brasa.

| Medida | Antes | Depois |
| --- | ---: | ---: |
| Loading do nível | 14,670 s | 5,685 s |
| `prewarm_s` do loading | 13,27 s | 4,30 s |
| FPS médio durante o loading | 15,7 | 40,5 |
| Frame p95 / máximo | 536,8 / 3921,0 ms | 18,7 / 2965,8 ms |
| Frames acima de 50 ms | 18 | 3 |
| Prewarm estático das 16 faces | 9158,0 ms | 624,9 ms |
| Média por face após a primeira | 551,6 ms | 17,5 ms |
| Prewarm do pool live medido isoladamente | 53,9 ms | 58,5 ms |

O primeiro cartão inclui a inicialização do viewport: 882,8 ms antes e 361,9 ms depois. As outras 15 faces caíram de 538–568,6 ms para 15,1–21,0 ms. Os logs e CSVs originais ficam nas pastas [before](before/) e [after](after/).

O log atual de `profile_loading_stall.gd` não traz as marcas temporárias de etapa, então o agregado aparece sob `scene_change`; o total, `prewarm_s` e frame máximo continuam medidos pelo script pedido. O perfil `static_ready` detalha o trabalho por face.

## Stalls restantes, não alterados

- O stall de 3,67 s do prewarm do LevelScreen caiu para 2,97 s, ainda em um frame de main thread. O log atual não tem marcas por subetapa, então o método não foi cronometrado isoladamente; pelo fluxo de `LevelScreen._ready`, o principal suspeito é `_prewarm_level_shadows`, que percorre os tipos do tabuleiro e dos decks e pede três sombras por textura. `UiHelpers.shadow_texture` reduz a alfa para até 256 px, faz blur separável em GDScript e constrói uma imagem para cada chave de cache. O frame de 1,01 s do `add_child` também permanece; nenhum deles foi mexido.
- O pico original de 564 ms no `prewarm_live_pool` não se repetiu: o prewarm isolado mediu 53,9 ms antes e 58,5 ms depois. O caminho cria quatro SubViewports em dois tamanhos, cada um com `World3D`, céu procedural, luzes, câmera e render inicial da carta cat. A criação e o primeiro render são compatíveis com o pico frio original; esta medição não separa compilação de shader de alocação de recurso/driver. O caminho não foi alterado.
