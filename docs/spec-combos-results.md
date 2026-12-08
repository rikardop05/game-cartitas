# Spec: Combos por velocidade e tela de resultado detalhada (W4.4, W4.5)

> Ciclo `docs/plan-qa-report-2026-12.md`, Onda 4, papel Gameplay & Tutorial. Origem: relatório de QA, §6.4.
> Status: **rascunho para aprovação** (orquestrador + usuário). Nada é codado antes do aceite.
> As regras do §3 do plano valem para tudo abaixo: sem condicional por número de Level, textos só pelo `Localizer`, arte dos packs (o que faltar vira pedido de asset), capturas antes/depois em 640x360, 360x640, 360x800 e 740x360, em PT e EN.

## 1. O que já existe (base conferida no código)

| Peça | Onde | Estado |
|---|---|---|
| Combo do shake | `scripts/ui/fx/screen_shake.gd` | `add_match()` sobe um nível de combo se a trinca vem em até **2,5 s** (`COMBO_WINDOW_S`). O trauma cresce por nível (`COMBO_TRAUMA`) até o teto de 0,6. O sinal `combo_changed(level)` existe "para o futuro som de combo" e **ninguém o escuta**. O tempo vem de `_process` (relógio de parede) e o nó roda com `PROCESS_MODE_ALWAYS`, então a janela **continua correndo com o jogo pausado**. |
| Efeito da trinca | `level_screen.gd` `_play_match` | Toca `play_match`, faz o mascote falar `match`, chama `_shake.add_match()`, mostra o brilho dourado e um `combo_burst` (atlas 8x2) por carta. |
| Som da trinca | `audio_manager.gd` `play_match()` | `triple_match.wav` num pool de 4 vozes. **Não há controle de pitch:** `_play_sfx` não mexe em `pitch_scale`. |
| Pontos | `endless_run.gd` `record_match` | Só o Infinito tem pontos (10 por carta), com o popup `+N` (`_pop_score`). **A campanha não tem pontuação.** |
| Estrelas | `GameController.calculate_stars` | Só por tempo (`time_thresholds`). Recorde salvo: `levels[id] = {completed, stars}` (melhor estrela). Não há tempo, combo nem número de tentativas salvos. |
| Painel de vitória | `level_screen.gd` `_show_victory_screen` | Arte `assets/ui/victory/`: `victory_board` com a janela `VICTORY_HOLE` (53% x 60% do quadro), título localizado sobre o louro, placa `victory_stars_N` com pop, e as placas Continuar/Repetir/Sair, que encolhem (`shrink`) para caber na janela. O Infinito reusa o mesmo painel com linhas de resumo. |
| Revelação da Carta de Herói | `hero_card_reveal.gd` + `_schedule_hero_card_reveal` | Sai **0,8 s depois** do painel quando `Game.last_hero_card` não está vazio. Isso só acontece na **primeira vitória com 3★** de um Level que tem `hero_card` (`ProgressManager.grant_hero_card`). A sequência (~2,5 s) é: escurecer, verso subindo, giro, raios e faíscas, nome, lore e botões. Um toque pula para o fim. Os sinais são `revealed`, `continued` e `collection_requested`. |

## 2. W4.4: Combos por velocidade

### 2.1 Regra

- **Janela de 7 s** (`COMBO_WINDOW_S`, ajustável entre 6 e 8 depois do teste no Note9). Uma trinca até 7 s depois da anterior sobe o combo. Passou disso, o próximo combo começa em x1.
- **Multiplicador x1 → x5:** o nível de combo é o número de trincas seguidas, e o multiplicador é `min(nível, 5)`. A sequência continua contando além de 5 para a estatística "maior sequência", mas o multiplicador para em x5.
- **O tempo é o do jogo:** a janela é medida pelo relógio do Level (`controller.timer.elapsed_seconds()`), e não pelo relógio de parede. Pausa, Ajuda, Configurações e segundo plano **congelam** a janela. Os testes ficam determinísticos.
- **Poderes não quebram o combo.** Desfazer, Segurar e Embaralhar não zeram a sequência: só o tempo zera. Isso fica explícito para o usuário confirmar (**Pergunta C1**).
- **Não mexe nas estrelas.** Estrela continua só por tempo, e os recordes de estrela existentes continuam válidos.

### 2.2 O que o multiplicador multiplica

- **Infinito:** os pontos da trinca (`10 x cartas x multiplicador`). O popup `+N` mostra o valor já multiplicado.
- **Campanha:** não há pontos hoje. O combo aparece (popup, som, shake) e vira estatística da tela de resultado ("Maior combo x4"). **Recomendação:** não criar pontuação na campanha neste ciclo, porque um número novo concorreria com as estrelas. **Pergunta C2.**

### 2.3 Feedback

| Nível | Popup | Som | Shake | Mascote |
|---|---|---|---|---|
| x1 | nenhum (só o burst de hoje) | `triple_match` no pitch 1,0 | trauma de hoje | `match` (cooldown de 8 s, como hoje) |
| x2 | "COMBO x2" | +2 semitons | degrau 2 | sem fala nova |
| x3 | "COMBO x3" | +4 semitons | degrau 3 | fala `combo` (pool novo, 3 falas) |
| x4 | "COMBO x4" | +5 semitons | degrau 4 | |
| x5+ | "COMBO x5" (com o nível real na estatística) | +7 semitons | teto | |

- **Pitch:** os degraus seguem uma escala maior (0, 2, 4, 5, 7 semitons, `pitch_scale = 2^(st/12)`), o que soa como subida e não como esticar o som. `AudioManager.play_match(level := 1)` ganha o parâmetro e `_play_sfx` passa a **sempre** definir o `pitch_scale`, voltando a 1,0 nos outros sons, para uma voz do pool não herdar o pitch. Não há som novo.
- **Popup:** o texto vem do Localizer (`combo_popup` = "COMBO x%d", igual nos dois idiomas, ou "COMBO" traduzido se o usuário quiser). Ele nasce sobre a Zona de Limpeza, centrado na trinca, com o mesmo estilo de rótulo dourado com contorno do `+N` do Infinito, sobe uns 16 px e some em 0,8 s. Um popup novo substitui o anterior, sem empilhar.
  - **Placa (A-3, entregue):** `assets/ui/fx/combo_plate.png`, 1499x384, moldura dourada com coroa, louros e fitas.
  - **Texto:** o rótulo "COMBO xN" vai no centro de pedra escura, que ocupa mais ou menos de 18% a 82% da largura e de 32% a 78% da altura (a medir no import), e encolhe até caber.
  - **Tamanho:** ~120 px de largura em 640x360 e ~110 px em 360x640, sem cobrir as cartas da Zona. Quando ela fica cheia, a placa sobe para cima da barra da Zona.
  - **Animação:** a placa e o texto fazem juntos o pop (0,7 → 1,0 com overshoot), sobem e somem.
- **Indicador da janela:** nenhum neste ciclo, porque a barra de tempo do combo exigiria arte e disputa espaço com a W2.7 no HUD. Fica registrado como possível evolução.
- **Haptics (W2.9, meu):** vibração leve na trinca. No combo, a mesma vibração um pouco mais longa a partir do x3, respeitando a opção das Configurações. No PC, nada.

### 2.4 Código

- **Nova classe pura `scripts/core/combo_tracker.gd`:** `register_match(now_s) -> level`, `level_at(now_s)`, `multiplier()`, `best_level` e `combo_count` (trincas com nível 2 ou mais). Ela não depende de nó e é testada sem cena.
- **`ScreenShake`** deixa de contar combo sozinho e passa a receber o nível (`add_match(level)`). A escada de trauma e o teto continuam iguais. A janela de 2,5 s some dele e, com ela, a divergência entre o combo do shake e o combo do jogo. Os testes de unidade de `next_combo` mudam junto.
- **`level_screen.gd` `_play_match`:** pega o nível no tracker e repassa ao áudio, ao shake, ao popup e ao Infinito (`record_match(cards, multiplier)`). O arquivo é compartilhado, então a mudança fica nesse ponto e o orquestrador é avisado.
- **O combo vive na tela, não no `GameController`:** o solver e a validação de tabuleiro não são afetados.

### 2.5 Aceite

- Trincas em até 7 s sobem o combo e mostram o popup a partir do x2. A oitava trinca seguida mostra x5, e a estatística guarda 8.
- O pitch sobe a cada degrau e os outros sons continuam no pitch 1,0.
- Uma pausa no meio do combo não o quebra: ao voltar, a janela continua de onde parou.
- As estrelas de uma partida são as mesmas com e sem combo (teste com a mesma sequência de jogadas e o mesmo tempo).
- No Infinito, os pontos saem multiplicados e o recorde salvo continua um número só.
- **Testes:** unidade do `ComboTracker` (janela, teto, pausa, estatísticas), smoke da trinca em sequência (popup e pitch) e `capture_combo_burst` estendido com o popup. Capturas nas 4 vistas, PT/EN.

## 3. W4.5: Tela de resultado detalhada

### 3.1 O que mostra (campanha)

| Linha | Origem | Exemplo PT / EN |
|---|---|---|
| Tempo | `timer.elapsed_seconds()` no fim | "Tempo 00:42" / "Time 00:42", mais "Novo recorde!" quando bate o melhor tempo salvo |
| Maior combo | `ComboTracker.best_level` | "Maior combo x4" / "Best combo x4" (some quando foi x1) |
| Bônus de precisão | ver 3.2 | 3 linhas com marca de feito ou não feito |
| Medalha | ver 3.3 | medalha ganha agora, ou já ganha antes, ou vazia |

As estrelas continuam na placa `victory_stars_N` de hoje, no mesmo lugar e no mesmo tamanho. A tela nova **acrescenta** e não troca nada.

### 3.2 Bônus de precisão

| Bônus | Regra | Texto PT / EN |
|---|---|---|
| Sem poderes | nenhum poder usado na partida | "Sem poderes" / "No powers" |
| Primeira tentativa | o Level nunca foi perdido nem reiniciado antes desta vitória (contador salvo `attempts` no `levels[id]`) | "De primeira" / "First try" |
| Mesa limpa | **proposta:** a Zona de Limpeza nunca chegou ao aviso (6 de 7 cartas) durante a partida | "Zona sob controle" / "Zone under control" |

"Mesa limpa", no relatório, não diz o que mede, porque toda vitória já limpa a mesa. A proposta acima mede jogo limpo sem chegar perto da derrota, e o dado já existe (é o aviso de `zone_warning`). Outra opção seria "sem usar os Baralhos de Apoio". **Pergunta C3.**

### 3.3 Medalha bônus (separada das 3★)

- **Regra:** vitória com os **3 bônus** ao mesmo tempo. A medalha é salva por Level (`levels[id].medal = true`) e nunca se perde.
- **Separada das estrelas:** não muda estrela, desbloqueio, recompensa nem Carta de Herói. Os recordes atuais continuam válidos. Ela é uma marca a mais.
- **Arte (A-4, entregue):** `assets/ui/rewards/medal.png`, 512x512, medalha dourada com coroa, pata e louros, na fita vermelha.
  - **Medalha ganha agora:** cai com pop e brilho.
  - **Ganha antes:** aparece direto, sem animação.
  - **Não ganha:** só há o estado "ganha". **Proposta:** a mesma arte com o material de escurecimento que as cartas cobertas já usam (`_dim_material`), em ~40% de opacidade, como um encaixe vazio. Se o revisor reprovar, a medalha simplesmente não aparece quando não foi ganha, e o estado vazio vira pedido de asset.
- **No mapa ou no detalhe do Level:** fica com a W4.6 (UI), junto com o recorde por Level. Eu entrego os campos salvos (3.5).

### 3.4 Layout e sequência

- **Onde:** dentro da janela do `victory_board` (`VICTORY_HOLE`), entre a placa de estrelas e as placas de botão. As placas já encolhem para caber (`shrink`). O bloco de detalhes tem altura fixa por orientação, para os botões não ficarem pequenos demais.
  - **Retrato (360x640, 360x800):** a janela tem altura de sobra, então cabem as 4 linhas.
  - **Paisagem (640x360, 740x360):** a janela é baixa (quadro de até 312 px). A proposta é tempo e combo numa linha, os 3 bônus como ícones lado a lado com legenda curta, e a medalha à direita. Se o revisor achar apertado, o plano B é uma `description_board` estreita à esquerda do quadro, sobre a coelha, com os detalhes, deixando a janela como está.
  - **Toque:** as placas de botão continuam com 44 px ou mais. É o critério que decide entre o plano A e o B.
- **Sequência (~1,6 s, um toque pula para o fim, como na revelação):**
  1. Painel e estrelas entram como hoje (0,35 s).
  2. O tempo conta de 00:00 até o valor final (0,5 s).
  3. O combo aparece.
  4. Os bônus marcam um a um (0,15 s cada).
  5. A medalha cai com pop, se ganha.
  6. Os botões ficam ativos desde o início: ninguém espera a animação para seguir.
- **Ordem com a Carta de Herói:** hoje a revelação sai num timer fixo de 0,8 s. Passa a sair **quando a contagem termina** (sinal `tally_finished`, ou na hora se o jogador pulou). Assim as duas nunca se sobrepõem.
- **Arte dos bônus:** a marca de feito ou não feito usa `collection/star_filled.png` e `star_outline.png` em escala pequena. Se o revisor achar que isso confunde com as estrelas do Level, vira **pedido de asset A-5** (selo de bônus feito/vazio).
- **Infinito:** a vitória de rodada mantém o resumo de hoje e ganha só a linha "Maior combo xN". Sem bônus e sem medalha.

### 3.5 Dados salvos (aditivos, combinados com a Forja, W3.5)

`levels[id]` ganha `best_time` (float, s), `best_combo` (int), `attempts` (int, soma em toda derrota e em todo reinício), `medal` (bool) e `bonuses` (o melhor conjunto já feito, para a W4.6 mostrar se quiser).

Segue o mesmo acordo do tutorial com a Forja: eu adiciono os campos com `from_dict` tolerante (padrão e checagem de tipo), e a Forja decide se eles entram na migração v1→v2 ou se bastam os padrões. Um save antigo carrega sem erro. Como a W4.6 também lê esses campos, os nomes são combinados com o Vitral antes de codar.

### 3.6 Aceite

- A vitória mostra tempo, combo, os 3 bônus e a medalha no visual do painel de hoje, em 640x360, 360x640, 360x800 e 740x360, PT e EN, sem texto cortado.
- As estrelas, o desbloqueio e a Carta de Herói não mudam por causa de combo, bônus ou medalha.
- A revelação da Carta de Herói só entra depois da contagem, ou logo após um toque que pula.
- A medalha persiste e um save antigo carrega.
- **Testes:** unidade das regras de bônus e medalha, smoke de vitória com e sem bônus, e `capture_end_screens` estendido. Capturas antes/depois.

## 4. Seção em aberto: possível tela de recompensa por 3 estrelas

> **Escopo não fixado.** O usuário ainda decide se ela existe e o que libera (arte ou carta do herói da fase). Esta seção só descreve como ela se encaixaria no que já existe.

### 4.1 O que já existe e se sobrepõe

A **revelação da Carta de Herói já é uma recompensa por 3★:** `grant_hero_card` só entrega a carta na primeira vitória com 3 estrelas, e a `HeroCardReveal` é a tela dessa entrega. Qualquer recompensa nova por 3★ precisa decidir a relação com ela, para o jogador não receber duas telas seguidas pela mesma conquista.

### 4.2 Pontos de encaixe

| Ponto | Hoje | Como a recompensa entraria |
|---|---|---|
| Quando concede | `ProgressManager.grant_hero_card(level, stars, hero_card)` devolve a carta nova ou `{}` | Um `grant_*` irmão (ou o mesmo, devolvendo uma lista de recompensas), a partir de um campo no JSON do Level (ex.: `"three_star_reward": {"kind": "art", "id": ...}`). É dado, não condicional por Level. |
| O que a tela lê | `Game.last_hero_card` | `Game.last_rewards: Array`, onde a Carta de Herói vira só um tipo entre outros. |
| Quando a tela entra | Depois do painel (ver 3.4: depois da contagem) | Igual. Várias recompensas viram uma fila, uma tela por vez, sem sobrepor. |
| Visual | `HeroCardReveal` (verso, giro, raios, faíscas, nome, lore, Continuar / Ver coleção) | A mesma sequência serve para uma arte: a "face" vira a ilustração em vez da carta. A tela já separa verso, face e textos, então o tipo da recompensa só troca a face e os textos. |
| Onde se revê | Coleção (`Game.open_collection(id, "levels")`, selo "novo" por `seen`) | Coleção ou uma galeria, com o mesmo controle de `seen` / `mark_seen`. |
| Saves antigos | `migrate_collection` entrega como "não vista" as cartas de Levels que já estão em 3★ | O mesmo padrão: quem já tem 3★ recebe a recompensa sem tela, só com o selo "novo". |

### 4.3 Formatos possíveis (para a decisão, sem recomendação de escopo)

- **(a) Estender a revelação atual:** depois da carta, uma segunda página com a arte do herói da fase. É uma tela só, com um passo a mais.
- **(b) Recompensa para o caso que hoje não dá nada:** repetir um Level que já tem a carta e fazer 3★ de novo (ou ganhar a medalha, 3.3) libera a arte. A revelação de hoje continua igual.
- **(c) Trocar o objeto:** a 3★ libera a arte, e a carta passa para outra conquista (ex.: a medalha). Muda a regra atual da coleção e exige migração.

Qualquer formato respeita: a medalha bônus continua **separada** das 3★ (W4.5), e a arte usada é entregue pelos packs (pedido de asset se faltar).

## 5. Pedidos de asset

| ID | Asset | Sem ele |
|---|---|---|
| A-3 | **Entregue em 08/12:** `assets/ui/fx/combo_plate.png` (1499x384) | n/a |
| A-4 | **Entregue em 08/12:** `assets/ui/rewards/medal.png` (512x512, só o estado "ganha") | Estado vazio: a mesma arte escurecida, se o revisor aprovar; senão a medalha não aparece |
| A-5 (se o revisor pedir) | Selo de bônus feito/vazio | `star_filled` / `star_outline` pequenos |

## 6. Perguntas para o usuário

- **C1:** Os poderes **não** quebram o combo, só o tempo. Ok?
- **C2:** A campanha continua **sem pontos**, com o combo virando estatística (recomendado), ou ganha pontuação?
- **C3:** O que é "mesa limpa": a Zona nunca chegou ao aviso de 6/7 (proposta) ou não usar os Baralhos de Apoio?
- **C4:** A medalha exige os **3 bônus** juntos (proposta) ou existem níveis (bronze, prata, ouro por número de bônus)?
- **C5:** ~~Encomendar a medalha e a placa?~~ Resolvida: as duas chegaram em 08/12. Fica só a questão do estado vazio da medalha (3.3).
- **Recompensa por 3★:** a decisão fica aberta (seção 4).

## 7. Arquivos previstos

- **Novos:** `scripts/core/combo_tracker.gd`, `scripts/core/result_summary.gd` (regras puras de bônus e medalha), testes em `tests/run_tests.gd` e um smoke de vitória detalhada.
- **Alterados (compartilhados, com aviso):** `level_screen.gd` (`_play_match`, `_show_victory_screen`, a ordem da revelação), `screen_shake.gd` (recebe o nível), `audio_manager.gd` (pitch), `endless_run.gd` (multiplicador), `progress_manager.gd` (campos de `levels[id]`), `mascot_lines.gd` e `localizer.gd` (pool `combo`, chaves `combo_*`, `result_*`, `bonus_*`, `medal_*`).
