# Revisão W2.1 — Volume por categoria (Vitral) — Lupa, QA — 08/12/2026

Capturas: `docs/visual-reference/w2_1_volume/after/` (32 capturas). O antes da página principal é `w2_3_glossary/after/after_settings_*`.

**Veredito: APROVADO, com 1 nit.**

| Item | Resultado | Evidência |
|---|---|---|
| Página principal sem deslocamento | OK. Diff por faixa de linha contra o antes: mudam só a faixa do slider→"Som" (y 460–495 em 360x640 menu PT; y 418–477 em 640x360) e o rodapé de versão (W3.3). Idioma, Orientação, Ambiente e Apagar progresso estão idênticos | `after_pt_menu_main_*` |
| Subpágina "Som" no mesmo painel | OK. Mesma arte, título "Som"/"Sound" na placa, check verde e X | `after_*_sound_*` |
| Rótulos legíveis | OK. "Geral/Música/Efeitos" e "General/Music/Effects" em creme sobre o miolo escuro, centralizados acima de cada trilha, legíveis em 360x640 e 740x360 | idem |
| Nada cortado em 360x640 | OK. "Restaurar padrão" e "Restore defaults" cabem na placa, e o último elemento fica acima do rodapé | `after_pt_menu_sound_portrait_360x640` |
| Trilhas alinhadas | OK. Os "−" e "+" das 3 trilhas estão na mesma coluna (x≈120 e x≈285 em 360x640). Handles conferem: Música ≈0.41 (40%), Efeitos ≈0.67 (70%) | idem |
| Menu = Level | OK. Mesma subpágina nos dois. Em 740x360 o painel do Level cabe com "Restaurar padrão" acima do check | `after_pt_level_sound_landscape_740x360` |
| PT e EN | OK | `after_en_*` |
| Paisagem sem moldura de linha nos sliders | OK, igual ao slider único anterior em paisagem | — |

## Nit (opcional)
- Retrato: nas linhas Música e Efeitos, a moldura da linha segue além do "+", com ~40 dp de trilha vazia à direita. É o espaço que o botão de mudo ocupa na linha Geral, e parece um slot vazio. Opções: encurtar a moldura dessas duas linhas ou centralizar a trilha. Não bloqueia.

## Ajuste (after2) — DEVOLVER 1 item
- 3 trilhas com a mesma largura e centralizadas: **OK** em 360x640, 360x800, 640x360 e 740x360, no menu e no Level, PT e EN. Isso fecha o nit do slot vazio.
- **DESVIO: o texto das placas pequenas invade as caixas das gemas (PT).**
  - Elemento: placas "Restaurar padrão" e "Mudo" na linha de ações (`settings_ui.gd`, `small_plate_button`).
  - Atual (`after2_pt_menu_sound_portrait_360x640`, ampliado 3x): o texto "Restaurar padrão" tem ~152 px, e o vão entre as caixas das gemas tem ~148 px. O "R" encosta na caixa da gema esquerda e o "o" na direita, sem margem. Em "Mudo", ícone + texto somam ~72 px para um vão de ~58 px: a nota fica sobre a borda da caixa da gema esquerda e o "o" encosta na direita. O mesmo acontece em 360x800, em 640x360 e em 740x360 (Level). O EN "Mute"/"Restore defaults" cabe, mas no limite.
  - Esperado: o texto e o ícone dentro do miolo da placa, com margem visível (≥ 4 dp) até cada caixa de gema, como nas placas de opção da página principal.
  - Sugestões: (a) em retrato, a placa do mudo só com a nota, sem texto, o que libera ~60 px para o "Restaurar padrão"; (b) dividir a largura da linha pela necessidade de cada texto (hoje fica ~115/195 px); (c) levar o "Mudo" para cima ou para baixo do "Restaurar". Reduzir mais a fonte (já está em ~11) prejudica a leitura e não é recomendado.

## Reenvio do ajuste (after2, 04:38) — APROVADO
- Mudo só com o ícone (badge com a nota) e "Restaurar padrão"/"Restore defaults" ocupando o resto da linha. O texto fica dentro do miolo, com margem visível até as duas caixas de gema, em 360x640 PT, 360x800 EN (Level), 640x360 PT e 740x360 PT (Level). Sem invasão. **OK.**
- Pendência de captura (não bloqueia): estado **mudo** (badge `music_off`, cinza), que não aparece nas capturas. Pedido: 1 captura PT 360x640 com o mudo ativo.
