# Revisao Lupa — W4.5 Resultado detalhado (Trinca), spec-combos-results.md §3 — 08/12
Capturas: docs/visual-reference/result_w45/ (4 vistas x PT/EN x first/medal/owned). So PC; contagem do tempo, pop da medalha e a revelacao da Carta de Heroi depois da contagem nao sao verificaveis em captura (aparelho). A-6 (arte final) nao existe: o cartao usa description_board.
## Veredito: APROVADO com ressalvas (plano B aceito) — 3 nits
- Cartao ResultPanel legivel nas 4 vistas, PT e EN: "Tempo 00:42" (+ "Novo recorde!" quando bate), "Maior combo xN" em dourado (some no x1, como a spec manda), 3 selos "Sem poderes / De primeira / Zona sob controle" (estrela cheia dourada / vazia esmaecida) e, na medalha, icone + "Medalha conquistada! (4/15)". Nao altera o painel Vitoria/estrelas nem os botoes (tamanhos iguais ao before).
- Posicao (plano B): paisagem = canto inferior esquerdo sobre a coelha (~245x95 dp em 640x360), sem tocar no painel Vitoria (folga ~30 dp) nem cortar; retrato = topo (nao cabe embaixo), 260–340 dp de largura, ~65 dp de altura, abaixo da faixa do status bar e acima do titulo VITORIA (folga ~15 dp). Cobre a moldura/HUD do topo (voltar, relogio) no retrato e a coelha em paisagem: aceito pela spec (plano B), nao ha botao coberto (pausa/voltar ficam inoperantes sob o painel de vitoria).
- Nit 1: texto pequeno (~8–9 dp) e os selos nao ganhos ficam em cinza escuro sobre pedra escura ("Sem poderes", "Zona sob controle" nas capturas first/owned): contraste ~2:1, dificil de ler (e o estado 'nao ganho'; mantem esmaecido mas elevar um pouco o brilho do texto).
- Nit 2: legenda da medalha "Medalha conquistada! (4/15)" fica espremida sob o icone, alinhada a direita; em 360x640 PT o final "(4/15)" encosta (~3 dp) na borda do cartao. Dar >= 6 dp ou quebrar em 2 linhas.
- Nit 3: em 640x360 o cartao nao tem a moldura inferior visivel junto a borda da tela (~8 dp de folga); ok.
Pendente no aparelho: contagem do tempo (some com toque?), pop da medalha, hero card esperando a contagem terminar, toque nos botoes com o cartao por cima.

## Reenvio (19:10): APROVADO
Selos nao ganhos legiveis (alfa 0.85), legenda da medalha em 3 linhas ("Medalha / conquistada! / (4/15)") com folga da borda em 640x360, 740x360, 360x640 e 360x800 (PT/EN). Sem regressao nos botoes. Aparelho segue pendente (contagem, pop, hero card).
