# Revisão — logo do menu em retrato (Vitral) — Lupa, QA — 08/12/2026

Referência: `docs/visual-reference/ref_menu_portrait_logo_2026-12-08.png`. Capturas: `docs/visual-reference/menu_logo_portrait/{before,after}`.

**Veredito: DEVOLVER 1 item (encaixe vertical da base no arco). Tamanho, centralização e ícones estão OK.**

Medidas comparadas na mesma escala (referência de 558 px de largura; `after_pt_portrait_360x640` reduzido para 558). A régua é a largura de pedra da placa, de pilar a pilar, sem os estandartes.

| Elemento | Referência | After 360x640 | Veredito |
|---|---|---|---|
| Largura do logo / largura de pedra da placa | ~470/525 = **0.90** | ~440/460 = **0.96** | OK (proporcional; o before era ~0.6) |
| Centro horizontal do logo | deslocado à esquerda (a ref parece recortada) | 280 vs centro da tela 279 | OK |
| Topo do logo × fileira de ícones | ícones fora do recorte | ~40 dp livres entre os ícones e o topo do logo | OK |
| **Base do logo sobre o arco** | a fita e as folhas cobrem **~3/4 da faixa de pedra do topo** (faixa y≈165–230, base da fita y≈215). O escudo central aparece só pela metade, sob o losango do logo, e os pináculos dos pilares ficam escondidos pela fita | a base da fita (y≈300) só **encosta** no topo da faixa de pedra (y≈300–380). A sobreposição com a faixa fica em ~10%. **Pináculos e escudo aparecem inteiros**, e o logo parece "flutuar" acima da placa | **DESVIO** |

## O que devolver
- **Elemento:** logo do menu em retrato (`scripts/ui/main_menu.gd`, `_layout_board`, ramo retrato).
- **Atual:** a base do logo encosta no arco. A sobreposição com a faixa de pedra superior é de ~10% da faixa, e o escudo e os pináculos ficam inteiros à vista.
- **Esperado (referência):** a base do logo cobre ~2/3–3/4 da faixa de pedra superior da placa, e o escudo central aparece só pela metade sob o losango do logo. Em 360x640 isso dá cerca de **+30 dp** de descida do logo, ou de subida da placa, mantendo a proporção. Há folga: ficam ~40 dp entre os ícones e o topo do logo. Conferir também 360x740 e 360x800, que hoje mostram o mesmo encaixe.

## Paisagem
640x360: o diff before→after fica só na faixa inferior animada (água e corda). O rect do logo e da placa é idêntico. **OK.**

## Observação (fora do escopo deste pedido, para o orquestrador)
Na referência, os botões do menu ocupam ~0.63 da largura de pedra da placa, contra ~0.47 hoje, e há 4 botões (com "Continuar", porque o save existe). Se a referência também vale para os botões, é outro item. Não bloqueia esta revisão.

## Reenvio — APROVADO
- Encaixe: com `after_pt_save_portrait_360x640` na escala da referência, a fita e as folhas cobrem os pináculos e ~3/4 da faixa de pedra superior. O escudo central aparece pela metade sob o losango, igual à referência. O mesmo vale para 360x740 e 360x800. **OK.**
- Botões (decisão do orquestrador): ocupam ~265/432 = **0.61** da largura de pedra (referência 0.63). O passo entre placas é ~0.21 da largura de pedra (referência ~0.20). As 4 placas (com save) cabem no miolo escuro em 360x640/740/800, e as 3 placas (sem save) ficam centradas. **OK.**
- Ícones do topo continuam livres. Paisagem: o diff fica só na faixa animada do canto inferior direito (pirata e barco), e o logo e a placa estão iguais. **OK.**
