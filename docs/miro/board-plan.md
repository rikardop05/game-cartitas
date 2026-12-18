# Board Miro - Claw & Crown

- Board: https://miro.com/app/board/uXjVEUSSdkE=/
- Projeto: E:/Cartitas (Godot 4.7)
- Papel: ARDOSIA, curadora do board
- Data do plano: 2026-12-15
- Status: **23 folhas de contato prontas**; envio pendente da cota diaria do MCP
  Miro (limite de 100 chamadas por dia no plano Free, atingido em 2026-12-15).

## 1. Objetivo

Manter o board organizado com todos os assets do jogo, em folhas de contato por
subcategoria, e com os links da demo e do APK. Fonte da verdade: o disco do
projeto, apoiado por `docs/cleanup/unused-files-audit.md` e pelo indice
`docs/miro/asset-index.md`.

## 2. Inventario (disco, sem `.import`)

| Secao | Itens | Imagens | Tamanho |
| --- | ---: | ---: | ---: |
| Cartas | 53 | 51 | 159,10 MiB |
| Herois | 86 | 83 | 200,58 MiB |
| Cenarios | 43 | 43 | 246,33 MiB |
| UI e HUD | 148 | 148 | 118,35 MiB |
| FX e Ambiente | 37 | 26 | 11,05 MiB |
| Fontes e Audio | 36 | 0 | 16,10 MiB |
| **Total** | **403** | **351** | **751,52 MiB** |

- A limpeza de 2026-12-15 removeu 20 arquivos e liberou 23,45 MiB.
- Cartas novas em `assets/cards/`, `assets/cards/layers/` e `assets/cards/3d/`.
  A secao Cartas esta **em transicao** para o 3D real no branch
  `feat/card-3d-layers` e sera atualizada de novo.
- `leaves_spring` e `leaves_winter` (e json) foram preservados por decisao do
  usuario; status `duvida`.
- `.import`, `.uid` e sidecars nao entram no board.
- `levels/` e `data/` sao dados de jogo, nao assets visuais.

## 3. Layout das secoes

O board ja tinha conteudo (698 itens), entao o Miro reposicionou o lote: a linha
ficou em **y = 20985**.

| # | Frame | x | y | Largura | Altura |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Links e Builds | 16000 | 20985 | 1400 | 900 |
| 2 | Cartas | 17550 | 20985 | 1750 | 2932 |
| 3 | Herois | 19450 | 20985 | 1750 | 4328 |
| 4 | Cenarios | 21350 | 20985 | 1750 | 3010 |
| 5 | UI e HUD | 23250 | 20985 | 1750 | 6870 |
| 6 | FX e Ambiente | 25150 | 20985 | 1750 | 2176 |
| 7 | Fontes e Audio | 27050 | 20985 | 1750 | 2800 |
| 8 | Indice | 28950 | 20985 | 2000 | 16500 (tabela pede ~18100) |

As folhas entram dentro do frame da sua secao, empilhadas na ordem da secao 5,
cada uma com rotulo acima (titulo + data). O y exato e calculado no sync a partir
do conteudo atual do frame. O frame cresce para caber.

## 4. Cartao Links e Builds

| Item | Arquivo local | Data | Tamanho | Branch | Link |
| --- | --- | --- | --- | --- | --- |
| Demo Windows | `build/demo/ClawAndCrown-demo.exe` | 2026-12-08 | 243,8 MB | `feat/levels-16-30` | pendente |
| APK Android | `build/android/ClawAndCrown.apk` | 2026-12-14 | 190,8 MB | `feat/levels-16-30` | pendente |

O APK e o de 190,8 MB, 14/12/2026 (181,99 MiB no disco). Outras variantes em
`build/android` nao entram no board.

## 5. Folhas de contato (23)

Regras: fundo neutro escuro (#1E1E22), miniaturas de no maximo 256 px, nome do
arquivo embaixo de cada uma, ate 24 assets por folha, 4 colunas, 1640 px de
largura. Cada folha vira **1 item** no board com titulo da subcategoria e data.

| Folha | Titulo | Assets | Dimensoes |
| --- | --- | ---: | --- |
| `cartas-faces-verso-coringa` | Cartas - Faces, Verso e Coringa | 16 | 1640x1420 |
| `cartas-camadas-2d-1` | Cartas - Camadas 2D 1/2 | 16 | 1640x1420 |
| `cartas-camadas-2d-2` | Cartas - Camadas 2D 2/2 | 16 | 1640x1420 |
| `cartas-moldura-3d` | Cartas - Moldura 3D (em transicao) | 5 | 1640x760 |
| `herois-retratos-hero-cards` | Herois - Retratos e Hero cards | 19 | 1640x1750 |
| `herois-expressoes-1` | Herois - Expressoes 1/3 | 18 | 1640x1750 |
| `herois-expressoes-2` | Herois - Expressoes 2/3 | 18 | 1640x1750 |
| `herois-expressoes-3` | Herois - Expressoes 3/3 | 17 | 1640x1750 |
| `herois-bunny-rig` | Herois - Bunny rig | 14 | 1640x1420 |
| `cenarios-fases-1-15` | Cenarios - Fases 1-15 | 23 | 1640x2080 |
| `cenarios-fases-16-30` | Cenarios - Fases 16-30 | 6 | 1640x760 |
| `cenarios-menu-memoria-mapa-loading` | Cenarios - Menu, Memoria, Mapa e Loading | 14 | 1640x1420 |
| `ui-kit-hud` | UI e HUD - Kit e HUD | 23 | 1640x2080 |
| `ui-icones-marca-extras` | UI e HUD - Icones, Marca e Extras | 13 | 1640x1420 |
| `ui-kit-v2-1` | UI e HUD - Kit v2 1/2 | 15 | 1640x1420 |
| `ui-kit-v2-2` | UI e HUD - Kit v2 2/2 | 15 | 1640x1420 |
| `ui-colecao-1` | UI e HUD - Colecao 1/2 | 16 | 1640x1420 |
| `ui-colecao-2` | UI e HUD - Colecao 2/2 | 15 | 1640x1420 |
| `ui-mapa-memoria` | UI e HUD - Mapa e Memoria | 18 | 1640x1750 |
| `ui-configuracoes` | UI e HUD - Configuracoes | 13 | 1640x1420 |
| `ui-derrota-vitoria` | UI e HUD - Derrota e Vitoria | 20 | 1640x1750 |
| `fx-ambiente` | FX e Ambiente - Ambiente | 20 | 1640x1750 |
| `fx-impacto-combo-outros` | FX e Ambiente - Impacto, Combo e Outros | 17 | 1640x1750 |

**367 assets em folhas** (todos menos os 36 de Fontes e Audio, que ficam na
tabela). Arquivos em
`C:/Users/Ricardo/AppData/Local/Temp/opencode/cartitas-miro-20261215/sheets/`.

## 6. Manifesto e sync incremental

`docs/miro/board-manifest.json` guarda:

- `sheets`: folha -> titulo, secao, data, arquivo, `sha256` da imagem,
  `content_key`, dimensoes, assets (caminho + `sha256`), `miro_item_id`,
  `miro_synced_sha256`, `miro_synced_at`;
- `items`: cada asset com secao, categoria, dimensoes/duracao, bytes, status,
  `sha256`, legenda e `sheet_id`;
- `pending_removals`: os 37 itens individuais ja subidos que serao removidos.

Politica:

1. Recalcular o `content_key` da folha a partir dos `sha256` dos assets.
2. `content_key` igual: reutilizar a imagem e nao chamar o Miro.
3. `content_key` diferente: regerar; se `miro_item_id` existir, subir a nova
   imagem, reposicionar e remover a antiga.
4. Folha nova: subir e gravar o id.
5. Nunca apagar item do board que nao esteja no manifesto.

## 7. Orcamento de chamadas MCP

Limite da conta: **100 chamadas MCP por dia** (plano Free).

Chamadas ja usadas em 2026-12-15 (primeiro sync, antes da mudanca para folhas):
cerca de 100 - 8 frames, cartao de links, legendas, tabelas, indice e 37
miniaturas individuais. A fase das folhas ainda nao gastou chamada.

| Etapa do proximo sync | Chamadas |
| --- | ---: |
| **Prioridade 1** - ler os 5 frames para achar ids das legendas/titulos antigos | 5 |
| **Prioridade 1** - rotulos das folhas + redimensionar frames + frame Indice (1 chamada) | 1 |
| **Prioridade 1** - subir 23 folhas (`image_get_upload_url` + `image_create`) | 46 |
| **Prioridade 1** - leitura de verificacao | 1 |
| **Prioridade 2** - remover em lote os 37 itens individuais e as legendas/titulos antigos | 1 |
| **Total planejado** | **54** |
| Teto do dia para remocoes (aprovado) | 90 |
| Margem | 36 |

O Links e Builds ja esta atualizado (demo, APK 190,8 MB de 14/12/2026, branch
`feat/levels-16-30`, links pendentes); se nada mudar, nao gasta chamada. O Indice
ja tem as 403 linhas - so o frame precisa crescer.

A remocao em lote usa 1 `canvas_update_from_svg` com todos os `data-deleted` de
uma vez (o MCP nao tem ferramenta de remocao em massa separada). Se a leitura dos
frames falhar, a remocao fica para o dia seguinte e o board-plan registra quantos
itens faltam.

Se as legendas individuais antigas forem removidas junto: +5 leituras de frame
para achar os ids = 55, ainda dentro de 60.

Teste em 2026-12-15 apos preparar as folhas: `user_who_am_i` ainda retornou o
erro de limite diario, entao nada foi enviado. Prontos para o proximo sync:
`delete_individuals.svg`, `sheets_labels.svg` e `sheets_plan.json`.

Alturas calculadas ao empilhar as folhas (y = 20985): Cartas 8572, Herois 13488,
Cenarios 7770, UI e HUD 22190, FX e Ambiente 6056.

## 8. Estado e pendencias

Feito em 2026-12-15:

- 8 frames; Links e Builds completo; legendas; tabela de Fontes e Audio; Indice
  com 403 linhas; 37 miniaturas individuais (ids no manifesto).
- **23 folhas de contato geradas** e registradas no manifesto com `content_key`.

Pendente:

- Enviar as 23 folhas quando a cota reiniciar e remover os 37 itens individuais
  (`delete_individuals.svg` pronto).
- **Aprovado em 2026-12-15**: remover tambem as ~376 legendas/titulos do layout
  individual antigo (todos criados por mim nos 5 frames de assets). Os ids sao
  lidos dos frames no sync e a remocao e em lote; tudo fica registrado no
  manifesto. Nada do usuario e tocado.
- Corrigir a altura do frame Indice (16500 -> ~18100) e a posicao da miniatura
  `collection_trophy.png` (deslocada 70 x 75 px).
- Cartas: nova atualizacao depois da revisao do 3D real.
