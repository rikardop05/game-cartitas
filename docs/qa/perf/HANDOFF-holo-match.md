# Handoff: performance da Zona e ajuste do holo 2D

Escrito pelo orquestrador em 2026-12-16 para o caso de a Obsidiana (Codex) ficar sem crédito no meio da tarefa. Este arquivo vale mais que qualquer memória antiga do ai-memory sobre a carta 3D.

## Estado

- **Performance: aprovada nos números.** Detalhes em `docs/qa/perf/README.md`.
  - Níveis a 1920x1080: Zona com 6 cartas foi de 21,5 para 60 fps; seleção e voo de 16,2 para 61 fps; Memória continua em 60.
  - Causa: cada carta da Clearing Zone mantinha uma SubViewport 3D em `UPDATE_ALWAYS` (até 8 durante o voo). Além disso, o blur da sombra da Zona sem cache travava cerca de 140 ms na primeira entrada de cada carta.
  - Correção aplicada pela Obsidiana:
    - `scripts/ui/level_screen.gd`: `_apply_zone_juice` e `_sync_zone_juice` agora usam a textura 3D estática mais o shader 2D `scripts/ui/card_juice.gdshader` (sway e foil). Ela não chama mais `_live_attach(art, "zone")`. A sombra da Zona é pré-aquecida no carregamento do nível.
    - `scripts/ui/cards/card_render_3d.gd`: 4 views temporárias criadas e aquecidas no carregamento, para hover e flip.
    - Medição: `tests/capture_level_performance.gd`, logs em `docs/qa/perf/before` e `docs/qa/perf/after`.
- **Pendente, reprovado no visual:** o foil 2D da Zona não bate com o foil 3D aprovado.
  - Comparação: `docs/qa/perf/before/zone_before_1920x1080.png` contra `docs/qa/perf/after/zone_after_1920x1080.png`, faixa da Zona em y 900 a 1070.
  - Depois do ajuste, a moldura de pedra e ferro ganha tinta arco-íris verde e roxa visível, e o personagem fica levemente lavado.
  - Também falta a exportação do exe da demo. Quem faz é o orquestrador, só depois da aprovação visual. Agentes não exportam.

## Decisão do orquestrador (2026-12-16)

O debug da Obsidiana (`holo_match/summary.txt` e `debug_live_strength10.png`) mostrou que o foil 3D quase não aparece.
- Na força normal ele contribui cerca de 0,01% na moldura e 0,06% no miolo.
- Mesmo com força 10, só aparece no papel. O `FrameFxOverlay` não pinta nem a moldura nem o personagem.

Portanto, o visual que o usuário aprovou na Zona não tem holo visível. Decisão: holo desligado no caminho 2D da Zona e sway mantido. O A/B passa a ser feito sem holo nos dois lados.

Consertar o overlay de foil e brilho do 3D fica como pendência separada, só se o usuário pedir holo visível.

## Tarefa que falta

Fazer o caminho 2D da Zona reproduzir o foil 3D aprovado, sem voltar o custo.

1. Referência aprovada: `scripts/ui/cards/card_3d_fx.gdshader`, linhas 48 a 52. O foil é multiplicado por 0.32, pela `mask` e pelo `strength_scale`, e as bandas usam 0.25 + 0.75.
   - Verifique o que `mask` e `strength_scale` valem em cada camada do 3D: moldura, papel e personagem.
2. Caminho 2D atual: `scripts/ui/card_juice.gdshader`, linhas 108 a 112, que usa `fx_scale` e `inner_rect`/`inner_strength`. Ele é chamado com `ZONE_HOLO`, `ZONE_SWAY_DEG` e `ZONE_JUICE_FOV` em `level_screen.gd` (`_apply_zone_juice`).
   - O que precisa bater com o 3D: a intensidade por região (moldura versus miolo), a fase, a velocidade das bandas e a amplitude visual do sway.
   - Se precisar de uniforms novos para isso, crie-os só no `card_juice.gdshader`. Não mude o visual dos outros usos do shader: hover 2D, giroscópio e escurecimento de profundidade.
3. Prova A/B sem ruído de animação, em `docs/qa/perf/holo_match/`:
   - TIME e fase congelados e iguais (o 2D tem `effect_time_override`), 3D live contra 2D estático, nas 6 cartas da Zona.
   - Recorte 2x da faixa da Zona.
   - Diff médio por carta, separado em moldura e miolo.
   - Meta: abaixo de 3% nos dois.
4. Medir de novo com `tests/capture_level_performance.gd`: Zona com 6 cartas e voo têm que continuar em 60 fps, com 0 views `UPDATE_ALWAYS` permanentes.
5. Testes: `tests/test_card_render_3d.gd` e `tests/test_card_render_3d_alpha.gd` (11 testes).
   - Comando para um teste: `Godot/Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/<arquivo>.gd`.

## O que já está aprovado e não pode mudar

- A carta em repouso.
- A cor da moldura (`frame_lit` × 0.96 mais o delta especular só da inclinação).
- A sombra suave da moldura sobre o papel.
- O personagem inclinado 12 graus, sem gap na barra de baixo.
- O holo aparece só na Clearing Zone.
- Medidor de moldura e papel: `python docs/qa/card-3d/measure_frame.py <pasta>`. Tem que continuar PASS.

## Regras da equipe

- Edite somente com as ferramentas Edit e Write. Nunca reescreva arquivos do projeto com Python ou shell.
- No `level_screen.gd`, só Edit em trechos pequenos. Releia o trecho antes de cada edição: outros agentes mexem no mesmo arquivo.
- Sem git, sem exportar APK ou exe, sem adb.
- Não rode a bateria completa (`tools/run_battery.sh`). Quem decide é o orquestrador, depois de revisar.
- Respostas sem aspas duplas.
- Carregue as skills Godot (shader, code-generation).
- Ao terminar, entregue o resumo com os caminhos dos arquivos e pare para revisão.
