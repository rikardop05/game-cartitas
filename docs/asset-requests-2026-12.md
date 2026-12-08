# Claw & Crown — Pedido de assets (ciclo QA 2026-12)

## Estilo (vale para todos)
- Fantasia medieval **pintada** (não pixel art), no mesmo acabamento da UI atual: metal escuro envelhecido com rebites, madeira, pergaminho e detalhes em ouro. Heróis animais antropomórficos.
- Referências no projeto: `assets/ui/hud/` (cronômetro, placas de estrelas), `assets/ui/kit/v2/Config_Icon.png` (engrenagem), `assets/ui/icons/icon_power_*.png` (poderes), `assets/ui/settings/` (painéis e botões).
- **PNG 32 bits RGBA**, fundo transparente, recorte limpo na silhueta: sem halo branco, sem sombra projetada, sem glow externo.
- **Nenhum texto escrito na arte.** Os textos são colocados pelo jogo, em PT e EN.
- O jogo reduz a arte com mipmaps, então entregue em alta resolução. A arte precisa continuar legível com ~24–32 px na tela.

## Lista
| # | Asset | Prioridade | Arquivo e tamanho | Descrição |
|---|---|---|---|---|
| 1 | Ícone de pausa | Recomendado | `hud/icon_pause.png`, ≥ 512×512 | Botão redondo do HUD com o símbolo de pausa (duas barras verticais), na mesma família e moldura da engrenagem `Config_Icon.png`. |
| 2 | Medalha | **Necessário** | `rewards/medal.png`, ≥ 512×512 | Medalha de ouro de recompensa por repetir uma fase com 3 estrelas: disco de ouro com uma coroa e uma garra em relevo (tema "Claw & Crown") e fita curta em cima. Precisa ser reconhecível em 24 px, porque também aparece no contador do mapa. Versões escuras ou bloqueadas são geradas pelo jogo. |
| 3 | Balão de fala do mascote | Recomendado | `ui/speech_bubble.png` + `ui/speech_bubble_tail.png` | Balão de pergaminho com borda pintada que **estica na horizontal** (9-slice): cantos e bordas uniformes, com ~48 px de margem em cada lado e centro liso. O rabicho vai num arquivo separado (~96×96), para o jogo posicionar à esquerda ou à direita. Corpo com ≥ 512×256. |
| 4 | Mão indicadora | Opcional | `tutorial/pointer_paw.png`, ≥ 512×512 | Pata de gato com luva de couro apontando com um dedo, inclinada a ~30°, para o tutorial indicar onde tocar. A ponta do dedo fica no canto superior esquerdo do PNG. |
| 5 | Placa COMBO | Opcional | `fx/combo_plate.png`, ~1024×384 | Placa ou faixa de metal e ouro, dinâmica, **sem texto**, onde o jogo escreve "COMBO x3". Centro limpo para o texto, com ~60% da largura livre. |
