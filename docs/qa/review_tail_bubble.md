# Revisao Lupa — rabicho pintado do SpeechBubble (Trinca) — 08/12
Capturas: docs/visual-reference/tail_bubble/ (before/after mascote 4 vistas x PT/EN x 3 falas; tutorial/ 4 vistas x 10 passos). Conferi mascote 640x360 PT/EN, 740x360 EN/PT, 360x640 PT/EN, 360x800 PT/EN (com zoom em 2) e tutorial 640x360 PT, 740x360 EN, 360x640 EN, 360x800 PT (6 passos cada). So PC.
## Veredito: DESVIO (1) + 2 nits
1. **Tutorial, placa de 2 linhas em retrato (360x640 EN passo 5 "Dark cards are covered..."; mesmo caso em PT):** o rabicho NAO some e fica desproporcional: ~75 dp de altura (a placa tem ~40 dp), cobre parte da Zona e chega ate o painel de Poderes ("Hold"/"Undo"). Trinca disse que no tutorial ele some quando nao cabe sem cobrir tabuleiro/carta alvo, exatamente esse caso. Esperado: rabicho ausente, ou na escala dos passos de 1 linha (~25–30 dp), sem tocar Zona/Poderes. Arquivo: scripts/ui/speech_bubble.gd (escala do rabicho pela espessura da borda / regra de ocultar) e tutorial_director.gd (posicionamento).
### OK
- Emenda invisivel (zoom 2x): filete de cima do rabicho sob a borda inferior, sem degrau nem linha; cor/papel iguais ao da placa. Rabicho atras da placa.
- Alinhamento: aponta para baixo-esquerda, na direcao do mascote em todos os baloes do mascote (4 vistas, PT/EN) e nos baloes de 1 linha do tutorial (Pegue esta carta, Hi! Let me show you, Muito bem); espelhamento nao testavel (so ha mascote a esquerda nas capturas).
### Nits
- Em paisagem (640x360/740x360) o rabicho sobrepoe os 1o slots da Zona (vazia nas capturas) e a ponta chega a ~2 dp do fim da tela; com cartas na Zona o rabicho cobriria a 1a carta: conferir no aparelho/captura com Zona cheia.
- Em retrato o rabicho dos baloes do mascote cobre parte do 1o slot da Zona (so madeira nas capturas).

## Reenvio (09/12): APROVADO (1 nit)
- 360x640 EN passo 5 (2 linhas): sem rabicho, nada cobre Zona/Poderes. Tutorial conferido em 640x360 PT, 740x360 EN, 360x640 EN, 360x800 PT: sem rabicho em nenhum passo (todas as placas ficam sobre a Zona), sem cobrir tabuleiro/carta alvo.
- Mascote paisagem: ponta do rabicho a ~2,5 dp da borda inferior (esperado ~3), emenda continua invisivel.
- Nit: no tutorial o rabicho praticamente nunca aparece nas vistas conferidas (a regra "some se tocar Zona" o elimina), entao a ligacao visual com o lobo fica so pelo "?" e pela posicao. Aceito; se quiser o rabicho no tutorial, reposicionar a placa fora da Zona (decisao de design, nao desvio).
