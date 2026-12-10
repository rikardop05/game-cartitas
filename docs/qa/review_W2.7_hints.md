# Revisao W2.7 dicas na moldura (Vitral), Lupa

Veredito: DESVIOS (2 a corrigir, 1 nit). Capturas: docs/visual-reference/w2_7_hints/after (1280x720 e 720x1280 = 2x; medidas em dp = px/2).

1. Icones do progresso ilegiveis (bloqueante). Direita: o icone de "cartas que faltam" e um retangulo roxo escuro de ~6x11 dp sobre trilho laranja, nao se le como carta (sem moldura/rosto); o icone de "espacos livres" e um contorno amarelo fino de ~6x11 dp, quase invisivel contra o laranja. Sem palavra, o jogador ve "27 7" sem saber o que e. Esperado: icone com pelo menos ~14 dp de altura e contraste proprio (placa escura atras, ou arte inteira da carta/encaixe), ou o texto alternativo que o Vitral propos ("Restam 27 · 5 livres" / "27 left · 5 free", via Localizer). Recomendo o texto, que cabe: ha ~60 dp livres entre a placa de estrelas e a quina direita em 360 de largura.
2. Texto da esquerda encosta no ornamento de folhas da quina (retrato 360x640 e 360x800, PT e EN): o "3"/"2" comeca em x~57 dp e a folha vai ate ~x~52 dp (a 2x: folha 120-235, texto 230+). Esperado: >=4 dp de folga depois da folha (comecar em x>=60 dp) ou encolher a fonte (ja ha ate 7) / encurtar. Em paisagem esta ok.
3. Nit: texto laranja-claro com contorno escuro sobre o trilho laranja tem contraste medio; legivel em 2x, vale conferir no Note9 (fonte 9 dp).

OK: estrela do pack aparece ao lado do numero; "2 ... por mais 27 s" muda certo no level_later; Infinito sem linha de estrelas e so progresso ao lado da placa de pontos; sem corte em 640x360/740x360/360x640/360x800, PT e EN.
Arquivo provavel: scripts/ui/level_screen.gd (dicas na moldura) e level_layout.gd.

## Reenvio (after2): APROVADO
- Progresso agora em texto ("Restam 27 · 7 livres" / "27 left · 5 free"), legivel, sem corte em 360x640, 360x800, 640x360 e 740x360, PT e EN; Infinito mostra "Restam 42 · 7 livres" ao lado da placa de pontos.
- Folga da esquerda: folha termina a 120 px (2x), texto comeca a 147 px = ~13 dp de folga (pedido: >=4 dp). Direita termina bem antes da quina.
- Nit 3 (contraste no Note9) segue para o roteiro do aparelho. Nao conferi o singular "1 livre" (nao ha captura).
