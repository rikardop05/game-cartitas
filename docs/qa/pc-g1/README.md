# pc-g1 - placas da Memoria, botao Infinito, barra de rolagem e limites do mapa

Capturas em janela real (sem `--headless`) a **1920x1080** e **1080x1920**, com o
oversample medido da janela (3.0), sem `oversample_override` fixo. Geradas por
`tests/capture_pc_g1.gd`:

```
Godot/Godot_v4.7-stable_win64_console.exe --path . --script res://tests/capture_pc_g1.gd
```

## Itens

| Item | Arquivos |
|---|---|
| Titulo da Memoria | `memory_title_plate_*.png` |
| Mesa aberta / travada | `memory_table_panel_*.png`, `memory_table_panel_locked_*.png` |
| HUD da Memoria (selo, pontos, tempo) | `memory_level_badge_*.png`, `memory_score_cell_*.png`, `memory_time_cell_*.png` |
| Tela cheia da Memoria | `memory_select_*.png`, `memory_hud_*.png` |
| Botao Infinito | `map_endless_button_*.png` |
| Botao Memoria | `map_memory_button_*.png` |
| Barra de rolagem | `map_scrollbar_portrait_1080x1920.png` (em paisagem 16:9 o mapa cabe e a barra nao aparece) |
| Mapa nos 4 limites | `map_limit_{top_left,top_right,bottom_left,bottom_right}_*.png` |
| Mapa no topo / no fim | `map_top_*.png`, `map_scrolled_*.png` |

## Antes

O estado anterior desta rodada nao pode ser recapturado sem reverter a arvore de
trabalho (ha mudancas nao commitadas de varias frentes). As capturas da rodada
anterior servem de referencia do antes, nos mesmos itens:

- `docs/qa/typography-audit/after3/` - `*_memory_select_crop_*`, `*_memory_hud_crop_*`,
  `*_map_crop_endless_button`, `*_map_crop_top_bar*` (1080x2220 e 2220x1080).
- `docs/qa/ui-f7c/` - `map_top`, `map_scrolled`, `btn_plate_*`, `score_plate`.
- `docs/qa/memory-f7f/` e `docs/qa/map-f7e/` - HUD da Memoria e calha do mapa.

## Verificacao

Testes ligados a mudanca (sem a bateria completa):

- `tests/smoke_map_drag.gd` - OK, incluindo cobertura do mapa nos 4 cantos (drag,
  inercia e barra) em 360x640, 360x800, 740x360 e 600x500.
- `tests/smoke_memory_screen.gd` - OK.
- `tests/smoke_memory_map.gd` - OK.
- `tests/smoke_map_input.gd` - OK.
- `tests/smoke_endless.gd` - OK, incluindo o texto e a estrela dentro da placa.
- `tests/smoke_main_menu.gd` - OK.

Skills carregadas: `godot-skills-godot-code-generation` e
`godot-skills-godot-scene-design`. A skill `script-validate` nao expoe ferramenta
MCP nesta sessao; a validacao foi feita com o proprio Godot (`--check-only` em
`ui_helpers.gd` e os smokes que compilam e executam `memory_screen.gd` e
`level_select_map.gd`).
