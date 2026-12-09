# Note9 (SM-N9600) — dia 2 (09/12, ~01:00–01:25) — Lupa
APK do tronco 02bad10 (lastUpdateTime 2026-12-09 01:00:30), paisagem, PT. Capturas em dia2/ (w00..w31). Nao toquei em "Apagar progresso"; uma notificacao do WhatsApp do usuario apareceu no topo e foi ignorada.
## OK
- **W3.1 cintilacao**: menu e Colecao em 6 e 3 capturas seguidas: so as faiscas e um balanco minimo do painel mudam; ceu/vitral estaticos, sem blocos nem cintilacao (diff do vitral = 0.0).
- **Vibracao**: `dumpsys vibrator` mostra OneShot 35 ms (uid do jogo) so no instante de cada trinca (3 trincas = 3 registros); nao vibra ao tocar carta. Combo x2 = mesma vibracao (spec: mais longa so a partir do x3, nao testado).
- **Combo x2 (W4.4)**: placa "COMBO x2" legivel, ~115 dp, centrada sobre a explosao da Zona, sem balao junto (balao escondido) nas duas vezes; sumiu sozinha sem deixar lasca de balao (x5 nao testado).
- **Pausa**: placa sem engrenagem, titulo centrado; voltar abre a pausa; voltar fecha (relogio 02:09→02:10, retomou); Reiniciar pede 2 toques ("Toque de novo para reiniciar", a confirmacao expira em ~2,5 s).
- **Fim de fase / W4.5**: vitoria com cartao "Tempo 02:36 / Maior combo x2 / 3 selos" legivel no canto inferior esquerdo; botoes Continuar/De novo/Sair intactos; voltar = Sair → mapa (estrelas 24/45 mantidas, sem regredir o 3★ do nivel 1).
- **Voltar**: mapa→menu; menu: toast "Aperte voltar de novo para sair" (nao fechei o app).
- **Derrota/Zona cheia**: com Zona cheia (7) e poderes disponiveis (Segurar/Desfazer) o jogo nao encerra — regra do codigo (`not powers.has("hold") and not powers.has("undo")`), nao e bug; mas o tutorial diz "Se a Zona encher sem trinca, voce perde" (texto vs regra: so informativo).
- Mascote: falas em PT inteiras ("Junte 3 na Zona de Limpeza!", "Boa combinacao!", "Limpinho!", "Ai. Preciso de um trio!", "A zona esta quase cheia...").
## DESVIOS
1. **(Trinca) Balao do mascote + rabicho cobrem cartas da Zona** (paisagem, aparelho): com 2 cartas na Zona ("Duas iguais? Ache a terceira!", w05_trio), 4 cartas ("Essa carta esta coberta...", w06_a) e 6 cartas ("A zona esta quase cheia...", w11_six) o balao (~22 dp de altura) cobre o topo da 1a carta e o rabicho (~60 dp) cobre a metade esquerda da 1a carta. A regra "balao some com cartas na Zona" nao vale no aparelho (as capturas PC eram com Zona vazia). Esperado: balao e rabicho fora da Zona ou ocultos quando houver carta. Arquivo: scripts/ui/mascot_hints.gd / speech_bubble.gd / level_screen.gd (posicao do balao).
2. **(Ponte, nit) Rodape "Versao 0.1.0" das Opcoes** (w30_opt): texto ~7 dp, marrom sobre pedra bege; legivel mas com contraste baixo (~2,5:1). Esperado: >= 4,5:1 ou ~9 dp.
## PENDENTE (preciso do usuario)
- **Tutorial completo (W4.1) com rabicho**: so aparece com save novo; exige "Apagar progresso" — NAO fiz (apagaria o progresso do usuario). Preciso de autorizacao ou de um save limpo.
- **Revelacao da Carta de Heroi apos a contagem**: carta do Nivel 9 ainda bloqueada (exige 3★ no Nivel 9); nao consegui por jogada cega.
- Combo x3+/x5 (haptica longa, pitch, lasca do balao), medalha nova; contraste das dicas da moldura (texto branco "3★ por mais..." sobre a moldura laranja esta legivel nas capturas).
- Retrato (rotacao do aparelho) nao testado; audio nao verificavel por captura.
