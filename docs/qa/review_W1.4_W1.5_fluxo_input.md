# Revisão W1.4/W1.5 (Ponte) — Lupa, QA — 08/12/2026

Pasta: `docs/visual-reference/fluxo_input_w14_w15/` (64 capturas). Referência do W0.3: `docs/qa/w0/pc_map_portrait_*`.

**Veredito: devolver 1 item (tooltip do foco no mapa). O resto está APROVADO.**

## (1) Telas em repouso: derrota, vitória, Hero Card
Diff de pixel before→after: herocard = 0 nas 4 capturas. Defeat/victory têm entre 47 e 507 px, só partículas e brilho animado. Sem mudança de layout. **OK.**

## (2) Foco por teclado (`*_keyfocus_*`)
Medido em `defeat_360x640_pt`: a luminância média da placa focada ("Tentar de novo") vai de **68.6 → 89.0 (+30%)**, e a placa cresce **~9%**. A placa sem foco ("Sair") fica em 64.0, sem mudança. Na vitória, "Continuar" focado fica maior e mais claro. Na Hero Card, "Continuar" fica bem destacado. Em 640x360 EN dá para ler qual botão está focado sem olhar o pulso. **OK.** Num frame parado o destaque é discreto; o pulso ajuda, e não exijo mais.

## (3) Mapa
- Retrato com progresso: o mapa agora enquadra os nós 3 a 5 inteiros (antes o 3 ficava cortado). O código é genérico (`_focus_span_x`: anterior, atual e próximo, com clamp), sem condicional por número de Level (ADR-0001 OK). **OK.**
- `map_hover_pin_`: o pino acende. **OK.**
- **DEVOLVER: tooltip do foco por teclado ("Nível 5 · 0 ★") desancorado e sobre outro nó.**
  - 640x360 (`after_map_keyfocus_640x360_pt/en`): a caixa do tooltip, de ~x 600–800 e y 495–540, fica à direita do pino e **cobre o medalhão de cadeado do nó 6** (centro ~640,490). Esperado: não cobrir nenhum nó; por exemplo acima do pino ou do lado oposto ao próximo nó.
  - 360x640 (`after_map_keyfocus_360x640_pt`): o tooltip aparece ~140 dp acima e à direita do nó 5 (caixa em ~x 300–440 e y 415–445, no arquivo de 540x960), entre os cadeados de outros nós. Não fica claro a qual nó ele se refere. Esperado: colado ao nó focado (logo acima do pino) e sem sobrepor outros medalhões.
- Pré-existente (não é desta entrega, só registro): em 640x360 o chip "∞ Infinito" (canto superior direito) se sobrepõe a dois medalhões de cadeado. O before mostra a mesma coisa.

## (4) Meu achado do W0.3
- `after_map_360x740_fresh` e `after_map_360x800_fresh`: **nós 1, 2 e 3 inteiros** na posição inicial. Antes, em 740 o nó 3 aparecia pela metade e em 800 ficava fora da tela. **W0.3 atendido.**
- `after_map_360x800_progress5`: o "0" que aparecia sob o cadeado sumiu, e o cadeado cobre o medalhão pintado. Aceito a explicação (era o nó 20 pintado na arte). **OK.**

## Extra
`after_herocard_360x640_pt` mostra "Nova Carta de Herói!" cabendo na largura. Isso fecha a pendência de captura que deixei na revisão do W2.3 (retrato). A paisagem PT (`after_herocard_640x360_pt`) também cabe.

## Reenvio (capturas das 04:04) — APROVADO
- Foco por teclado no mapa: o rótulo próprio aparece com o painel escuro translúcido do tema.
  - 360x640: colado à esquerda do pino do nó 5, sem cobrir nenhum cadeado.
  - 640x360: na diagonal abaixo e à direita do selo "5" (~8–20 dp de folga), sobre a ponte e sem cobrir nó, cadeado ou pino.
  - Dá para ler e fica claro a qual nó o rótulo pertence. **OK.**
- Chip "∞ Infinito" (640x360): passou para o muro do castelo no canto inferior direito e não se sobrepõe mais a cadeados. **OK.**
