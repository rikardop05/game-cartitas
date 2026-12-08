# Revisão W2.4 — Rodapé: "x0" da Reserva e Zona com 7 encaixes (Vitral) — Lupa, QA — 08/12/2026

Capturas: `docs/visual-reference/w2_4_footer/{before,after}` (26+26). PT/EN; 360x640, 360x740, 360x800, 640x360 e 740x360; estados start, zone e reserve_open.

**Veredito: APROVADO, com 1 nit (paisagem).**

| Item | Resultado |
|---|---|
| (1) "x0" da gaveta fechada | OK. Antes, o ícone e o "x0" ficavam sobre a gema central, e a base do texto encostava no fim da tela (o rótulo ia de 624 a 647 numa tela de 640). Agora a borda pintada aparece inteira, e o ícone e o "x0" ficam à direita da gema, centrados na faixa e inteiros nos 3 tamanhos de retrato |
| Fileira deck/poderes +4 px | OK. Não encosta nos blocos de canto da gaveta e não desloca mais nada |
| (2) Zona com 7 encaixes desde o início | OK. Em retrato, 4+3 molduras douradas esmaecidas ocupam as 2 fileiras do miolo. A carta que chega ocupa o encaixe exatamente (360x640: carta x 225–318 sobre o encaixe 222–318, no arquivo de 720). O painel agora tem função visível em vez de parecer vazio, e a arte vem do pack (`card_frame_standard_open`) |
| Gaveta aberta | OK. Igual ao antes, com a aba e o "x0" no topo da gaveta |
| PT/EN | OK, nada aqui depende de texto além do "x0" |

## Nit (paisagem, não bloqueia)
- 640x360/740x360 `zone`: os 7 encaixes têm a altura da carta, então a moldura dourada de cada encaixe atravessa a borda superior e a inferior do painel, e passa por cima dos losangos decorativos da borda (x≈825 e x≈1215 no arquivo de 1280). As cartas já faziam isso antes, e o encaixe repete o tamanho da carta. Mesmo assim, a linha fina sobre o losango parece um erro. Opções: desenhar o encaixe só no miolo de madeira (inset vertical da borda), ou deixar como está, por consistência com a carta.

## Asset
- O ícone de carta da aba é um StyleBoxFlat creme (pré-existente). Fica registrado como pedido de asset: um ícone pequeno de carta/baralho no estilo do pack para a aba da Reserva.

## Reenvio (after2) — APROVADO
- Ícone da aba: miniatura de `card_frame_standard.png` (borda dourada, miolo roxo), à direita da gema e alinhada com o "x0", nos 3 tamanhos de retrato. Arte do pack; o pedido de asset fica cancelado. **OK.**
- Paisagem: os encaixes ficam só na madeira, entre os losangos, sem cruzar a borda nem os losangos, em 640x360 e 740x360. A carta que chega continua com o tamanho de antes. **OK.**
