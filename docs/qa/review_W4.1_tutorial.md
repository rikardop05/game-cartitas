# Revisao W4.1 tutorial (Trinca), Lupa

Veredito: DESVIOS (2 a corrigir, 3 nits). Capturas: docs/visual-reference/gameplay_w41/tutorial_after_* (conferi 360x640 PT, 640x360 PT, 360x800 EN, 740x360 EN, os 10 quadros de cada, com zoom nos quadros 1, 2, 5, 7 e no botao Pular).

## A corrigir
1. Placa "Pular tutorial" cortada na paisagem (640x360 e 740x360, PT e EN). A placa tem a largura da arte (~147 dp, cap = logo + 30) e a coluna do logo tem ~80 dp: o banner direito sai pela borda da tela (cortado), e o banner esquerdo passa por cima do montante direito da moldura do Tabuleiro; a borda de baixo encosta no topo do painel de Poderes. Esperado: placa inteira dentro da tela (>= 4 dp da borda), sem cobrir a moldura. Opcoes: reduzir a placa preservando a altura de toque 44 (so a arte pode ser menor que a area de toque), ou ancora-la a esquerda da coluna ate caber. Arquivo: scripts/ui/tutorial/tutorial_director.gd `place_skip` (w = logo.size.x + 30 e centrada no logo).
2. Retrato 360x640 e 360x800: o banner direito da placa Pular encosta no icone de musica (sem folga, ~0 dp). Alvo de toque proximo demais para um botao que sai da fase. Esperado: >= 6 dp de folga. Mesmo ponto de codigo.

## Aviso (decisao sua)
3. Ressalva conhecida do passo 2 em 360x640 confirmada, mas piora: a placa "Agora ache mais duas iguais!" cobre ~30 px (1,5x) do canto inferior esquerdo da proxima coruja, que e um alvo do proprio passo 3. Se o recuo for barato, escolher a faixa que nao cubra nenhuma carta alvo (a regra da spec e "fora do alvo"); se nao for, aceito como nit.

## Nits
4. O recorte do veu e um retangulo de borda dura (caixa mais clara em volta da carta), e o anel dourado (ring.png) nao se distingue nos quadros parados: o que se ve e a moldura verde-dourada da carta e a pata. A spec pede recorte suave + anel pulsando; pode ser o quadro da captura fora do pulso. Conferir no aparelho.
5. A linha "Restam 9 · 7 livres" (W2.7) continua visivel no tutorial, em letra minima sob o veu (ilegivel). Ou esconder no tutorial junto das estrelas, ou aceitar.
6. "Pegue esta carta." e os demais textos cabem em 1-2 linhas sem corte nas 4 vistas; "Cartas escuras estao cobertas..." fica a ~4 dp do rubi esquerdo em 360x640 (apertado, sem corte).

## OK
- Veu com recorte no alvo, pata na carta/Desfazer/Zona, placa de fala nova (sem rabicho) fora do alvo na maioria dos passos e fora das cartas da Zona; estrelas, relogio, logo e linha "3 por mais" ocultos; despedida "Muito bem! Vamos a primeira fase." / "Well done!" ok; PT e EN sem texto cortado; poderes nao usados esmaecidos; so Desfazer ativo no passo 8.
