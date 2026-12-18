# Memória: viradas 3D e voo da whale

PC em janela real a 1920×1080, Godot 4.7 Compatibility, RTX 5070, VSync em 60 Hz. Cada linha de virada mede uma janela de 1,5 s começando após o segundo toque; o tempo síncrono de cada toque é registrado à parte. O roteiro usa a mesa 5, semente 20261216, três pares aquecidos e depois três pares medidos.

## Virada de par — antes e depois

| Par | Face | FPS médio antes → depois | Pico de frame antes → depois | `TIME_PROCESS` médio antes → depois | Pico de `TIME_PROCESS` antes → depois | Toque 1/2 síncrono antes → depois | Views `UPDATE_ALWAYS` máx. |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | leaf | 61,2 → 60,1 | 29,29 → 17,02 ms | 29,44 → 13,96 ms | 29,59 → 16,97 ms | 22,39/23,98 → 0,27/2,24 ms | 2 → 2 |
| 2 | frog | 61,1 → 60,1 | 29,10 → 16,83 ms | 19,32 → 6,39 ms | 29,05 → 15,72 ms | 21,85/23,59 → 0,32/1,97 ms | 2 → 2 |
| 3 | duck | 61,1 → 60,0 | 29,02 → 16,83 ms | 22,52 → 9,16 ms | 28,99 → 15,39 ms | 22,03/22,24 → 0,29/0,94 ms | 2 → 2 |

O pico caiu de 29,29 ms para 17,02 ms, abaixo da meta de 20 ms. O pico do segundo toque caiu de 23,98 ms para 2,24 ms. As duas views usadas na virada continuam no pool de quatro views, em 512 px; não há criação nem resize durante a jogada.

### Isolamento das hipóteses

| Ensaio sem a correção | Pico de frame nas três viradas | Pico do segundo toque | Resultado |
|---|---:|---:|---|
| MSAA 4x, estado original | 29,29 ms | 23,98 ms | Base |
| MSAA 2x nas views do pool | 30,86 ms | 23,83 ms | Sem ganho mensurável |
| Faces da mesa pré-renderizadas nas views live | 36,97 ms | 24,09 ms | Sem ganho mensurável |

O custo estava no setter da rotação do flip. A cada frame, `_apply_rotation()` reconstruía duas malhas de personagem com grade 65×65, mesmo quando o blend do pivô já estava saturado e inalterado. Agora `Card3D` só reconstrói as malhas quando o ângulo de inclinação ou o blend do pivô muda; a fórmula, a geometria resultante e a animação permanecem iguais.

O caminho medido não faz leitura síncrona da viewport durante o flip. O pré-aquecimento das faces e a redução do MSAA não removeram os picos; a eliminação das reconstruções repetidas levou todos os frames medidos para menos de 20 ms.

## A/B visual da virada

Capturas a 1920×1080 com a mesma mesa, semente, par e número de frames após o segundo toque. Cada folha mostra antes à esquerda e depois à direita.

- [Início da virada](ab_flip_start.png)
- [Meio da virada](ab_flip_mid.png)
- [Fim da virada](ab_flip_end.png)

Arquivos originais: [antes](before/) e [depois](after/). As três fases mantêm o mesmo enquadramento 3D, a troca da face a 90 graus e o retorno ao repouso.

## Voo da whale

No PC, a captura percorreu sete seleções de nível 8 com janelas de 0,85 s, sem views `UPDATE_ALWAYS`. A face whale apareceu na quarta seleção neste estado do projeto: toque síncrono 2,49 ms, pico de frame 16,72 ms e pico de `TIME_PROCESS` 3,93 ms. O maior pico do roteiro foi 18,55 ms na seleção wolf, portanto não houve custo específico da whale no PC.

No Note9, as rodadas usadas pelo relatório da Forja registraram para whale 85,83 ms, 72,77 ms e 67,62 ms de pico, com `sync_ms` de 15,26 ms, 20,09 ms e 19,65 ms, sempre com zero views live e pool 4. A troca de face no PC não reproduziu esses picos. No fluxo atual, `CardRender3D.prewarm_all()` renderiza as faces no loading e `_prewarm_level_shadows()` cria as variantes de sombra para todos os tipos do tabuleiro e dos decks; a ghost de voo usa a textura estática cacheada. Não há evidência de leitura de textura ou sombra em falta na chamada da whale, então o caminho de voo ficou sem alteração para a Forja repetir no Note9.

Os dados PC por frame e o comando de captura ficam em [whale_after/measurements.log](whale_after/measurements.log) e [capture_whale_flight_perf.gd](../../../tests/capture_whale_flight_perf.gd). As viradas estão em [before/measurements.log](before/measurements.log) e [after/measurements.log](after/measurements.log), geradas por [capture_memory_flip_perf.gd](../../../tests/capture_memory_flip_perf.gd).

## Verificações

- `run_card_3d_tests.gd`: 13 testes, 0 falhas.
- `run_memory_tests.gd`: 21 testes, 0 falhas.
- `smoke_memory_screen.gd`: passou em headless.
