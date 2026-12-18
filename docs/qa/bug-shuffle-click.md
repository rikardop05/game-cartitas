# Bug: cartas sem resposta ao toque depois do poder Embaralhar

Investigador de bugs de input/poderes · branch `feat/art-2x-medals-menu` · Godot 4.7 · 2026-12-11
Diagnóstico apenas: nenhum arquivo de `scripts/` ou `scenes/` foi alterado.

## 1. Causa raiz

**O Godot escolhe o alvo do clique pela ordem dos nós na árvore e ignora o `z_index`. O jogo ordena as cartas só pelo `z_index = layer` e nunca reordena os filhos de `board_container`.**

- `scripts/ui/level_screen.gd:1918-1925` (`render()`): cria o nó de cada carta uma vez e faz `board_container.add_child(node)`.
  - Na primeira renderização as cartas já vêm ordenadas por layer (`board_cards.sort_custom(... a.layer < b.layer)`, ~linha 1913). Por isso a árvore, o desenho e o clique concordam.
  - Em nenhum lugar há `move_child` em `board_container`. O grep de `move_child` só acha zona, reserva, FX e tutorial.
- `scripts/ui/level_screen.gd:2231-2239` (`_update_board_card_node`): ao rerenderizar, só atualiza `position`, `size`, `z_index = layer` e `disabled`.
  - O `z_index` muda **o desenho**, não **quem recebe o clique**.
- `scripts/core/board_manager.gd:~150-195` (`redistribute`) + `game_controller.gd:217` (`use_refresh_typed`): o Embaralhar mantém os ids das cartas e troca a **posição, a camada e o tipo** delas (`_apply_arrangement` reatribui `card.layer`).
  - Resultado: uma carta que estava no fim da árvore (criada por último, porque estava numa camada alta) pode passar para a camada 0.
  - Ela fica **desenhada embaixo** e coberta (`disabled = true`), mas continua **acima na ordem de clique**.
  - Uma carta que agora está na camada 2, visível no topo e disponível, tem filho com índice menor. Onde as duas se sobrepõem, o toque vai para a carta de baixo.
  - A carta de baixo está `disabled`: o Button não emite `pressed`. O toque só dispara o balanço "carta coberta" (`_on_board_card_gui_input` → `_on_blocked_card`, ~linha 3357) e a dica "covered card".

Sintoma do usuário: a carta aparece livre e no topo, mas "clicar não faz nada".

### Por que é intermitente
Só falha quando o toque cai numa área em que uma carta disponível (`z_index` maior) está sobreposta por uma carta coberta com índice de filho maior (`z_index` menor).
Isso depende de três coisas:
- da seed do embaralho;
- da camada que cada slot sorteou para cada carta;
- do ponto exato do toque.

As partes não sobrepostas da carta respondem normalmente. Sem embaralhar o defeito não existe, porque a árvore está em ordem de layer.

## 2. Evidência

**Prova mínima do comportamento do Godot** (script de rascunho no scratchpad): dois Buttons sobrepostos, A criado primeiro com `z_index=5` e B criado depois com `z_index=0`. Um clique na sobreposição foi para **B** (o desenhado por baixo).

**Sonda de hit-test** (`docs/qa/probe_shuffle/probe_shuffle_click.gd`). Para cada carta AVAILABLE ela amostra 7×7 pontos e conta onde o clique vai para um nó desenhado por baixo. Foram 8 embaralhos por fase:

| Fase | cartas disponíveis auditadas | com área roubada | com **centro** roubado |
|---|---|---|---|
| sem embaralhar (fase 6) | 153 | 0 | 0 |
| 1 | 64 | 17 | 7 |
| 5 | 183 | 83 | 52 |
| 6 | 206 | 111 | 74 |
| 10 | 303 | 169 | 128 |
| 13 | 424 | 253 | 180 |
| 15 | 461 | 266 | 188 |

(Fases 2-4, 7-9, 11, 12 e 14 têm perfil igual: de 25% a 60% das cartas disponíveis ficam com área roubada. Os valores estão no log da execução.)
Quanto maior a fase e quanto mais camadas, pior. Depois do primeiro embaralho a fase 6 já tem várias cartas disponíveis cujo centro não responde.

**Prova com entrada real** (`probe_real_click.gd`, `Input.parse_input_event`, 1 clique por execução, fase 6, seed 1000, depois do embaralho):

| Tipo de carta | Resultado |
|---|---|
| Disponível, centro livre (c4, c5) | 2 de 2 jogaram |
| Disponível, centro roubado (c0, c2, c10, c11) | 4 de 4 **não responderam** (`blocked_taps` +1: só o balanço da carta coberta) |

(Nota: o canvas é escalado; é preciso converter com `root.get_final_transform()`. Sem isso o primeiro teste deu resultados inconsistentes.)

## 3. Escopo: todos os caminhos que movem ou recriam cartas

Poderes existentes (`PowerManager.POWERS`): **hold**, **undo**, **refresh** (Embaralhar). Não há outros.

| Caminho | Veredito | Evidência |
|---|---|---|
| **Refresh / Embaralhar** | **AFETADO (grave)** | Tabela acima. Troca a camada dos nós já criados e não reordena a árvore. |
| **Undo (carta volta da zona para o tabuleiro)** | **AFETADO, leve / risco** | O nó é removido quando a carta sai do tabuleiro (`render()` → `_remove_cached_node`) e **recriado no fim da árvore** com `layer` possivelmente baixa. Sonda `undoall` (toca e desfaz cada carta disponível): fase 3, 10/240 cartas com sliver roubado e **0 centros**; fase 10, 104/1332 e **0 centros**. O ladrão aí é uma carta **habilitada** (toque no canto leva a outra carta jogável), não uma coberta. Fica pior **combinado com o Embaralhar**: depois de embaralhar, a carta desfeita volta no fim da árvore com uma camada que já não combina com a ordem. |
| **Hold / Reserva (ida)** | **Não afetado** | Move cartas **da zona** para a reserva. Não toca em `_board_nodes` nem em `board_container`. |
| **Carta que volta da Reserva** (`_on_reserve_return`) | **Não afetado** | Volta para a **zona**, nunca para o tabuleiro. A reserva usa `reserve_container` e `_reserve_nodes`, com `move_child` próprio por índice (linha ~2010). Risco residual só em estado, ver abaixo. |
| **Baralhos de apoio (A/B)** | Não afetado pelo defeito | Botões próprios. O Embaralhar só atualiza o tipo do topo. |
| Início de fase / Endless nova rodada | Não afetado | Os nós são criados do zero, já em ordem de layer. |

Risco relacionado (não causa o bug): `redistribute` usa só as cartas ativas do tabuleiro. Uma carta na zona (origem tabuleiro) mantém a posição e a camada antigas. Se o Undo a devolver, ela volta ao slot original, que ficou vago. Os testes não acharam colisão nem estado inválido.

## 4. Proposta de correção (não aplicada)

**Onde:** `scripts/ui/level_screen.gd`, em `render()` logo após o loop que cria e atualiza os nós do tabuleiro (~linha 1936).
Garantir que a **ordem dos filhos de `board_container` siga o layer**, com desempate estável.

- Montar a lista dos nós vivos ordenada por `(layer, índice de criação)`.
- Para cada posição `i`, se `node.get_index() != i`, chamar `board_container.move_child(node, i)`.
- Só `Button` de carta vivem em `board_container`, então o índice puro serve.
- Custo: só rodar quando a assinatura de layers mudar. Já existe `_blocker_cache_signature`; pode-se guardar uma assinatura própria de ids e layers para não reordenar em todo `render()`.
- Cobre os dois casos (Embaralhar e Undo), porque o nó recriado também é reposicionado.

Alternativas descartadas ou complementares:
- Tornar nós cobertos `MOUSE_FILTER_IGNORE`: perde o balanço de carta coberta (W2.6) e não resolve o canto entre duas cartas disponíveis.
- Trocar `z_index` por ordem da árvore e remover `z_index`: é mais simples, mas há outras camadas dependentes (ghosts, FX) e o ganho é pequeno. A reordenação resolve com menos risco.

## 5. Testes de regressão sugeridos

Convenção do projeto: scripts `tests/smoke_*.gd` por glob, rodados por `tools/run_battery.sh` e pelo pre-push. Comando manual:
`Godot/Godot_v4.7-stable_win64_console.exe --headless --path E:/Cartitas --script res://tests/<nome>.gd`.

1. **`tests/smoke_board_pick_order.gd` (novo)**, modelo `tests/smoke_refresh.gd`:
   - Para as fases 3, 6, 10 e 15 e 10 seeds cada (`controller.rng.seed`), usar `scene._on_power("refresh")`.
   - Aguardar `_power_animation_active == false`.
   - **Invariante determinística:** a sequência `board_container.get_children()` tem `z_index` **não decrescente**.
   - **Invariante de clique:** para toda carta AVAILABLE, nenhum ponto da grade 7×7 do seu retângulo tem como alvo (último filho que contém o ponto) um nó com `z_index` menor. Reaproveitar `_tree_top_at` da sonda.
2. **Mesmo teste após Undo:** tocar cada carta disponível, usar `undo`, repetir as invariantes. Cobrir também Embaralhar → Undo na mesma sequência.
3. **Reserva e Hold:** manter `smoke_reserve.gd`. Acrescentar uma checagem de que Hold e retorno da reserva não alteram a ordem dos filhos do tabuleiro.
4. Opcional, pontual: um teste unitário puro do helper de ordenação, se ele for extraído de `render()`.
5. Evitar teste por clique sintético: precisa de janela, de conversão de coordenadas (`get_final_transform`) e altera o tabuleiro. Os dois scripts de `docs/qa/probe_shuffle/` ficam como referência de reprodução.

## 6. Como reproduzir

```
# causa (hit-test), uma fase, 8 embaralhos
Godot/Godot_v4.7-stable_win64_console.exe --headless --path E:/Cartitas \
  --script res://docs/qa/probe_shuffle/probe_shuffle_click.gd -- 6 8 refresh
# undo: toca e desfaz cada carta disponível
... probe_shuffle_click.gd -- 6 0 undoall
# prova com clique real (1 clique): tipo stolen|free, índice k
... probe_real_click.gd -- 6 1000 stolen 0
```

Arquivos em `docs/qa/probe_shuffle/` são rascunhos de diagnóstico (fora de `scripts/` e `scenes/`) e podem ser apagados depois.
