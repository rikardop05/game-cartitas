Modelo: SubQ Savant 1.4 Free (provider opencode-go, id subq-savant-1.4-free) - auditoria de 2026-12-15

# Auditoria de arquivos nao usados - Cartitas Infinity

Auditoria somente leitura de `E:/Cartitas`, feita sobre o estado atual do disco. Nada foi apagado, movido ou renomeado. Este relatorio e o unico arquivo criado.

## Resumo

| Classe | Arquivos | Tamanho | MB liberaveis |
| --- | ---: | ---: | --- |
| REMOVER | 1 | 960 B | 960 B (certeza) |
| DUVIDA | 22 | 25.265.525 B (24,10 MiB) | ate 24,10 MiB, se validadas |
| MANTER-ALERTA | 9 | 3.604.835 B (3,44 MiB) | 0 (referenciados) |
| MANTER (forte ou dinamico) | 504 | ~739,7 MiB | 0 |
| **Total auditado** | **536** | **~767 MiB** | |

O lixo seguro hoje e so o `.tmp` do REMOVER. O ganho real potencial esta nas DUVIDA: 21,92 MiB sao as 4 copias nao cortadas das expressoes do bunny e 1,10 MiB e o `kit/v2/menu_.png`, que so aparece em teste.

**Atualizacao (2026-12-15):** a limpeza autorizada foi executada - ver a secao Executado no fim deste documento. Os totais acima descrevem o estado anterior a ela.

## Pastas legadas (listadas a parte)

| Pasta | Existe no disco | Tamanho | Situacao |
| --- | --- | ---: | --- |
| `assets/cards/legacy/` | nao | 0 B | ja removida em 2026-11-02 (registrada em `docs/ASSET-AUDIT.md`); o `.gitignore` ainda cita a pasta |
| `assets/ui/npc/` | nao | 0 B | ja removida em 2026-11-02; o `.gitignore` ainda cita a pasta |

## Escopo e exclusoes

- Incluidos: `assets/`, `scenes/`, `scripts/`, `levels/`, `data/`, `icon.png`, `icon.ico`, `project.godot`, `export_presets.cfg`.
- `resources/` nao existe no projeto.
- Excluidos por instrucao: `.godot/`, `Godot/`, `build/` (2.036,1 MB), `art_src/` (477 MB), `.maestri/`, `addons/`, `godot-mcp/`, `.godot-mcp/` e `docs/qa/`.
- `docs/qa/` (excluido): **4.219 arquivos, 3.357,5 MB**. E historico versionado de capturas de QA; nada foi auditado la.
- Pastas vazias no momento da auditoria (0 arquivos): `NewHP/`, `web-development/`, `.tmp_yt/`.
- `.import` e `.uid` foram auditados como sidecars, separadamente do conteudo (secao propria abaixo).

## Metodo

1. Inventario: 536 arquivos de conteudo candidatos nas pastas do escopo (`assets/`, `scenes/`, `scripts/`, `levels/`, `data/` e os 2 icones da raiz), sem os 389 `.import` e 86 `.uid`, que foram auditados separadamente.
2. Corpus de referencia: **448 arquivos de texto** do projeto (`.gd`, `.tscn`, `.tres`, `.gdshader`, `.json`, `.cfg`, `.godot`, `.md`, `.py`, `.sh`, `.txt`, `.fnt`, `.csproj`, `.sln`), sempre fora das pastas excluidas.
3. Para cada candidato, busca por:
   - caminho `res://` completo e caminho relativo;
   - `uid://` do `.import` (asset importado) ou do `.uid` (script/shader/cena);
   - nome do arquivo com extensao e nome-base sem extensao;
   - familias dinamicas montadas em codigo (`%s`, `%d`, concatenacao com constantes de diretorio), com o conjunto de valores resolvidos quando possivel;
   - uso por `tests/`, `tools/` e pelo build (`export_presets.cfg`).
4. Classificacao:
   - **REMOVER**: nenhuma referencia (nem caminho, nem uid, nem nome, nem familia dinamica).
   - **DUVIDA**: so referencia fraca (apenas teste/doc/ferramenta, nome sem extensao, ou familia dinamica ambigua).
   - **MANTER-ALERTA**: parece legado, mas esta referenciado.
   - **MANTER**: referencia forte (caminho/uid em codigo de jogo) ou familia dinamica resolvida.
5. Todas as buscas foram feitas com `Select-String` do PowerShell sobre o corpus (o `rg` nao esta no PATH desta maquina). O corpus nao inclui `.import` para nao contar a auto-referencia de cada asset.

## Familias dinamicas validadas

Estas familias explicam a maior parte dos arquivos mantidos; cada arquivo da familia foi cruzado com os valores possiveis.

| Familia | Fonte | Valores / resultado |
| --- | --- | --- |
| `card_%s.png` | `UiHelpers.card_texture` (`ui_helpers.gd:65`) | todos os `CardTypeRegistry.TYPES` + joker; usado tambem por memory/mapa |
| `card_%s_bg/_char.png` + `card_frame.png` | `UiHelpers.card_layers` (`ui_helpers.gd:71-79`) | 15 tipos (14 + joker) x 2 + frame = 31 PNGs |
| `heroes/%s.png`, `heroes/hero_%s.png` | `HeroRoster.HERO_DIR` e `texture_path` | 14 herois conhecidos (HEROES + EXTRA_HEROES + CAMPAIGN_OVERRIDES + fallback) |
| `expressions/<hero>/<mood>.png` | `HeroRoster.EXPRESSIONS` (`hero_roster.gd:50-135`) | 13 herois x 4; bunny usa `hero_bunny_*.png` |
| `backgrounds/level_%02d[_portrait].png` | `UiHelpers.background_path` (`ui_helpers.gd:1056-1081`) | L7-15 individuais; 16/21/26 por bloco de 5; Endless usa 15 |
| `levels/level_%s.json` + `tutorial.json` | `LevelLoader.level_path` (`level_loader.gd:14`) | 30 fases + tutorial |
| `hud/stars_%d.png`, `hud/icon_stopwatch.png` | `hud_texture(name)` em `level_screen.gd` | 1-3 estrelas + relogio |
| `icons/icon_power_%s.png` | `icon_power_%s` em `level_screen.gd` | hold, undo, refresh |
| `map/pin_%s.png`, `map/lock_%s.png` | `MapArt.pin_texture` / `lock_texture` (`map_art.gd:54-64`) | pin gold/vine/arcane; lock stone/ice/vine/arcane |
| `collection/%s.png`, `generated/%s_open.png` | `collection_screen.gd` (`ART_DIR`, `FRAMES`, linha 856) | frames standard/selected/locked, fundos, silhuetas, placas |
| `menu_backgrounds/*.png` | `main_menu.gd:104-109` + `collection_screen.gd:43` | 6 de 6 |
| `kit/v2/*.png` | `V2_KIT_DIR` em `level_screen.gd` / `main_menu.gd` | praticamente todo o kit v2 |
| `settings_glyphs_%d.fnt/.png` | `UiTypography.GAME_FONT_SIZES` = [24, 32, 48, 80] | 4 variantes + atlas base |
| `leaves_%s.png`, `wind.png`, `mist.png`, `rain.png`, `sand_gust.png`, `particles_small.png` | `AmbientLayer` (`ambient_layer.gd:14-46,254`) | ver DUVIDA para os nao usados |

## REMOVER

| Caminho | Tamanho | Prova | Motivo |
| --- | ---: | --- | --- |
| `assets/ui/collection/silhouettes/hero_cat.png.import28331121775.tmp` | 960 B | 0 ocorrencias do nome em 448 arquivos; nao e um recurso importavel (extensao `.tmp`); e o unico `*.tmp/*.bak/*.orig/*~` do projeto fora das pastas excluidas | residuo de importacao, seguro remover |

## DUVIDA

| Caminho | Tamanho | Prova | Parecer |
| --- | ---: | --- | --- |
| `assets/ui/heroes/expressions/bunny/defeat.png` | 5.933.976 B | 0 referencias no corpus; `HeroRoster.EXPRESSIONS` (linhas 93-98) mapeia bunny para `hero_bunny_defeat.png`; `MANIFEST.md:47` diz que estas copias 1024x1536 sao as originais nao cortadas | forte candidato a remover; validar que nada carrega `expressions/bunny/` |
| `assets/ui/heroes/expressions/bunny/sequence.png` | 5.854.257 B | idem | idem |
| `assets/ui/heroes/expressions/bunny/bad_choice.png` | 5.669.954 B | idem | idem |
| `assets/ui/heroes/expressions/bunny/thinking.png` | 5.524.009 B | idem | idem |
| `assets/ui/kit/v2/menu_.png` | 1.148.395 B | unica referencia de codigo: `tests/smoke_main_menu.gd:21`; `docs/ASSET-AUDIT.md:216` ja registrava 0 uso em producao | test-only; remover se o teste for ajustado |
| `assets/fx/ambient/wind_alt.png` | 441.988 B | `AmbientLayer.WIND_SHEET` usa `wind.png`; nenhum perfil ou codigo cita `wind_alt` | variante sem uso atual |
| `assets/fx/ambient/leaves_winter.png` | 337.385 B | `AmbientProfiles` nao usa `leaf_atlas = winter`; o atlas so e carregado em `ambient_layer.gd:254` | familia dinamica ambigua |
| `assets/fx/ambient/leaves_spring.png` | 315.150 B | `AmbientProfiles` nao usa `leaf_atlas = spring` | familia dinamica ambigua |
| `assets/ui/kit/icon_close_green.png` | 320 B | so `tests/` e `docs/`; nenhum script de jogo referencia `icon_close_green` | legado pequeno |
| `assets/ui/kit/icon_plus.png` | 251 B | so `tests/` e `docs/`; a barra de volume atual nao usa os botoes +/- | legado pequeno |
| `assets/ui/kit/icon_minus.png` | 160 B | so `tests/` e `docs/`; idem | legado pequeno |
| `assets/fx/ambient/*.json` (11 arquivos) | 39.680 B no total | `ambient_layer.gd` carrega os `.png` direto; nenhum `load/FileAccess` aponta para estes json; `tools/build_env_atlases.py` grava todos e le apenas `particles_small.json` | metadado de atlas; remover so se a ferramenta nao for mais reexecutada |

Os 11 json da ultima linha sao: `leaves_autumn.json` (1.969 B), `leaves_fantasy.json` (2.230 B), `leaves_spring.json` (2.217 B), `leaves_summer.json` (2.220 B), `leaves_winter.json` (1.969 B), `mist.json` (1.696 B), `particles_small.json` (18.902 B), `rain.json` (1.859 B), `sand_gust.json` (1.728 B), `wind.json` (1.921 B), `wind_alt.json` (2.969 B). Nenhum deles tem `.import` (json nao e importado).

## MANTER-ALERTA

Parecem legados, mas estao referenciados - nao remover sem revisar o codigo.

| Caminho | Tamanho | Prova | Motivo |
| --- | ---: | --- | --- |
| `assets/ui/background_castle.png` | 2.048.725 B | `UiHelpers.background_path` (`ui_helpers.gd:1073-1078`) | fallback de L8+; hoje sombreado pelas pinturas por nivel/bloco |
| `assets/ui/background_castle_portrait.png` | 1.046.050 B | idem | idem |
| `assets/ui/settings/font/settings_glyphs.png` | 487.723 B | pagina do `.fnt` base; `ui_typography.gd:85` | atlas de fallback quando a variante `_NN` nao existe |
| `assets/ui/settings/font/settings_glyphs.fnt` | 11.259 B | `ui_typography.gd:85`; `tests/capture_settings_font.gd` | fallback |
| `assets/ui/heroes/expressions/MANIFEST.md` | 5.247 B | documento de origem das expressoes | arquivo de apoio, nao asset |
| `assets/ui/loading/font/OFL.txt` | 4.427 B | licenca SIL OFL da fonte PirataOne | manter por licenca |
| `assets/ui/hero_cards/README.md` | 656 B | pasta de arte futura, sem PNG entregue | arquivo de apoio |
| `assets/ui/kit/panel_powers.png` | 497 B | `level_screen.gd` | fallback do painel de poderes quando o board pintado falta |
| `assets/ui/kit/icon_accept.png` | 251 B | `volume_row.gd` / `level_screen.gd` / `main_menu.gd` | fallback do handle de volume |

## Sidecars `.import` e `.uid`

- **389 `.import`** auditados: **0 orfaos**. Todos os `source_file` apontam para arquivos existentes.
- **86 `.uid`** auditados em `assets/`, `scenes/`, `scripts/`, `levels/`, `data/`: **0 orfaos**.
- Nenhum arquivo importavel ficou sem sidecar (exceto `.json` e `bunny_rig.tscn`, que nao precisam).
- O unico residuo e o `.tmp` listado em REMOVER.

## Observacoes

- `scripts/`: 81 `.gd`; **nenhum script orfao**. Os que nao aparecem por caminho sao usados por `class_name` (ex.: `MapArt`, `AmbientProfiles`, `PowerManager`, `BoardBuildResult`).
- `scenes/`: 7 `.tscn` em `scenes/` + `bunny_rig.tscn`; todos referenciados (5 telas por `game.gd`, `loading.tscn` no `project.godot`, `card_impact_fx.tscn` por script, `bunny_rig.tscn` pelo mascote).
- `levels/`: 30 fases + `tutorial.json`; todas carregadas dinamicamente por `LevelLoader`.
- `data/`: 4 json, todos com referencia direta no codigo.
- Ja existia uma auditoria anterior em `docs/ASSET-AUDIT.md` (2026-11-02); as 38 remocoes dela ja nao estao no disco, e este relatorio as considera apenas como historico.
- Nenhum asset grande desta rodada ficou sem explicacao: os maiores diretorios (`assets/ui/heroes` ~222 MiB, `assets/ui/backgrounds` 149 MiB, `assets/cards/layers` 84 MiB, `assets/ui/menu_backgrounds` 54 MiB) estao todos referenciados por codigo ou familias dinamicas resolvidas.
- O `.gitignore` ainda lista `assets/cards/legacy/` e `assets/ui/npc/`, mas as pastas nao existem mais.

## Executado (2026-12-15)

O orquestrador autorizou, para esta tarefa, apagar arquivos e editar dois testes (excecao a regra de somente leitura). Nada mais foi tocado.

### Arquivos apagados

| Caminho | Tamanho | `.import` apagado junto |
| --- | ---: | ---: |
| `assets/ui/collection/silhouettes/hero_cat.png.import28331121775.tmp` | 960 B | nao tinha |
| `assets/ui/heroes/expressions/bunny/defeat.png` | 5.933.976 B | 959 B |
| `assets/ui/heroes/expressions/bunny/sequence.png` | 5.854.257 B | 965 B |
| `assets/ui/heroes/expressions/bunny/bad_choice.png` | 5.669.954 B | 971 B |
| `assets/ui/heroes/expressions/bunny/thinking.png` | 5.524.009 B | 964 B |
| `assets/fx/ambient/wind_alt.png` | 441.988 B | 1.177 B |
| `assets/fx/ambient/wind_alt.json` | 2.969 B | nao tinha |
| `assets/ui/kit/v2/menu_.png` | 1.148.395 B | 1.161 B |
| `assets/ui/kit/icon_close_green.png` | 320 B | 1.213 B |
| `assets/ui/kit/icon_plus.png` | 251 B | 1.178 B |
| `assets/ui/kit/icon_minus.png` | 160 B | 1.183 B |

- **20 arquivos apagados** (11 de conteudo + 9 `.import`), **24.587.010 B = 23,45 MiB** liberados.
- A pasta `assets/ui/heroes/expressions/bunny/` foi removida por ter ficado vazia.
- `leaves_spring`, `leaves_winter` e os demais json de `assets/fx/ambient/` foram preservados, como pedido.

### Testes editados

| Arquivo | Edicao |
| --- | --- |
| `tests/smoke_main_menu.gd` | `menu_.png` removido de `MENU_V2_ASSETS` |
| `tests/test_asset_references.gd` | removidas as 3 linhas de `icon_close_green.png`, `icon_minus.png` e `icon_plus.png` |

### Verificacao pos-execucao

Busca por cada nome removido (`hero_cat.png.import28331121775`, `expressions/bunny`, `wind_alt`, `menu_.png`, `icon_close_green`, `icon_plus`, `icon_minus`) em `scripts/`, `scenes/`, `tests/` e `tools/`: **0 ocorrencias**, exceto `wind_alt` em `tools/cut_ambient_atlas.py` (linhas 11, 17 e 406). `tools/build_env_atlases.py` **nao** gera nem cita `wind_alt` - ele escreve os json de metadados dos atlases. Nenhuma ferramenta foi editada.

### Testes rodados

| Comando | Resultado |
| --- | --- |
| `Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/smoke_main_menu.gd` | **SMOKE OK** (2 avisos de ObjectDB/resources no exit, padrao do headless) |
| `res://tests/test_asset_references.gd` via `res://tests/run_tests.gd` | **7 de 7 testes do suite PASS** |
| `res://tests/run_tests.gd` (bateria completa) | **500 testes, 1 falha** |

A unica falha e `test_card_render_3d.test_headless_fallback_returns_the_flattened_png` (`CardRender3D autoload is registered`): pre-existente e sem relacao com os assets removidos. O `--script` direto em `test_asset_references.gd` nao encerra porque o suite e `RefCounted` (sem loop principal); por isso ele foi rodado pelo runner, como orientado.
