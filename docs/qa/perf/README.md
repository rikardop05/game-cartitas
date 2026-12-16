# Performance da carta 3D

Capturas em janela real a 1920×1080, Godot 4.7 Compatibility/OpenGL, RTX 5070; nível 8 com 84 cartas, 3 s por estado, janela mantida em foco. A primeira tabela compara o baseline antes da correção com a captura final depois. FPS e draw calls vêm da janela; `TIME_PROCESS` é a média do monitor Godot em ms. Frame médio e pico são calculados como `1000/FPS médio` e `1000/FPS mínimo`.

| Modo / estado | FPS médio/mín. antes → depois | Frame médio/pico ms antes → depois | `TIME_PROCESS` médio ms antes → depois | Draw calls médios antes → depois | Views `UPDATE_ALWAYS` médias/máx. antes → depois |
|---|---:|---:|---:|---:|---:|
| Níveis — tabuleiro parado | 60,6/58,5 → 60,3/59,1 | 16,5/17,1 → 16,6/16,9 | 23,21 → 32,55 | 181,4 → 180,9 | 0/0 → 0/0 |
| Níveis — Zona com 3 cartas | 41,8/36,9 → 60,0/59,2 | 23,9/27,1 → 16,7/16,9 | 71,40 → 4,13 | 209,9 → 182,9 | 3/3 → 0/0 |
| Níveis — Zona com 6 cartas | 21,5/9,9 → 60,0/59,5 | 46,5/101,0 → 16,7/16,8 | 64,09 → 9,51 | 228,9 → 174,9 | 6/6 → 0/0 |
| Níveis — seleção e voo | 16,2/6,9 → 61,0/58,8 | 61,7/144,9 → 16,4/17,0 | 229,49 → 272,20 | 243,4 → 178,9 | 7,60/8 → 0/0 |
| Memória — mesa parada | 60,0/58,4 → 60,0/59,4 | 16,7/17,1 → 16,7/16,8 | 2,23 → 2,84 | 15,0 → 15,0 | 0/0 → 0/0 |
| Memória — 3 pares resolvidos | 60,0/59,7 → 60,0/59,5 | 16,7/16,7 → 16,7/16,8 | 14,70 → 17,41 | 39,1 → 37,0 | 0/0 → 0/0 |
| Memória — virada de par | 61,1/33,8 → 60,1/30,1 | 16,4/29,6 → 16,6/33,2 | 19,71 → 22,47 | 49,8 → 49,2 | 0,33/2 → 0,33/2 |

## Causa em 3 linhas

1. Antes, cada carta da Clearing Zone mantinha uma SubViewport 256×256 em `UPDATE_ALWAYS`: 3 views baixavam a média a 41,8 fps, 6 a 21,5 fps e o voo chegava a 8 views/16,2 fps.
2. A primeira entrada de cada carta bloqueava 138–156 ms; o blur de sombra da Zona `(3.4, 0.62)` sem cache consumia cerca de 95–105 ms, enquanto 10 `render()` repetidos custavam 1,6 ms e não readquiriam views.
3. A Zona agora anima a textura estática 3D com o shader 2D existente, pré-aquece a sombra no carregamento e reserva 4 views para hover/flip; depois, os estados de Níveis ficam em 60–61 fps sem views permanentes, criação ou resize.

## Capturas

- Zona antes: [zone_before_1920x1080.png](before/zone_before_1920x1080.png)
- Zona depois: [zone_after_1920x1080.png](after/zone_after_1920x1080.png)
- Referência Memória antes/depois: [before](before/memory_reference_1920x1080.png), [after](after/memory_reference_1920x1080.png)
- Dados brutos: [baseline](before/measurements.log), [captura final](after/measurements.log)

O monitor de FPS usa a janela temporal de 3 s e os mínimos preservam o frame mais lento observado. Em Memória, a média permaneceu em aproximadamente 60 fps e as viradas usaram até 2 views nas duas capturas; o mínimo de uma única virada variou de 33,8 para 30,1 fps.

## Correção e verificação

- `level_screen.gd`: a Clearing Zone mantém a textura 3D estática e aplica sway pelo shader 2D; o foil usa uma máscara do papel por face, pré-computada junto com o render estático. A sombra de contato é pré-aquecida junto com as outras variantes antes da primeira jogada.
- `CardRender3D`: 4 views temporárias são criadas e aquecidas no carregamento para hover/flip. Na amostra final, 0 views foram criadas/redimensionadas durante o jogo; `render()` repetido 10 vezes teve 0 readquisições.
- Testes: `test_card_render_3d` e `test_card_render_3d_alpha` passaram (12 testes, 0 falhas). Não existe `tests/test_level_screen` no projeto.

## Aceite visual da Zona e foil só no papel

O A/B congelado sem foil foi aprovado: no repouso, o diff médio foi 0,0137% na moldura e 0,0103% no miolo. Em movimento, a diferença média de 7,2854% na moldura e 8,6705% no miolo foi aceita como limite conhecido, causada pela paralaxe das camadas 3D ausente na textura achatada.

O foil voltou apenas no papel. A máscara por face combina o alfa do fundo, o recorte de personagem e o alfa da moldura, com feather interno de aproximadamente 1 px; ela é criada no prewarm junto do render estático. O shader 2D segue o sway existente e aplica bandas diagonais lentas. Os demais usos de `card_juice.gdshader` mantêm `paper_holo_strength=0`.

A prova em [holo_paper](holo_paper/README.md) compara foil desligado e ligado nos mesmos TIME congelados, a 0, 2 e 4 s, nas seis cartas da Zona. Foram capturadas três intensidades: 0,75, 1,00 (configuração do jogo) e 1,25. Em toda a matriz, o diff máximo ficou em 0,4338% na moldura e 0,4311% no personagem; a variação média do papel ficou entre 4,5145% e 9,8094%.

Com intensidade 1,00, a nova captura de desempenho em janela real a 1920×1080 marcou 60,0 FPS médios na Zona com seis cartas (mínimo 58,6) e 60,0 FPS médios na seleção e voo (mínimo 49,1 durante a transição). Ambos os estados ficaram com 0 views `UPDATE_ALWAYS`, 0 views novas e 0 redimensionamentos. Os dados estão em [perf_after](holo_paper/perf_after/measurements.log).
