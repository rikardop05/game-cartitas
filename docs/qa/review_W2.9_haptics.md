# Revisão W2.9 — Vibração e página Aparelho (Vitral) — Lupa, QA — 08/12/2026

Capturas: `docs/visual-reference/w2_9_haptics/after/` (32, celular simulado com giroscópio forçado).

**Veredito: DEVOLVER 1 item (fonte reduzida na página Aparelho). Layout aprovado.**

| Item | Resultado |
|---|---|
| Página principal no celular com 5 linhas | OK. Em paisagem: Idioma, Orientação, Ambiente, Som \| Aparelho e Apagar progresso acima do check, sem sobreposição. No Level, Ajuda entra e Som \| Aparelho fica acima do check. Em retrato, 6 linhas no menu e 6 no Level, todas cabendo em 360x640. A decisão de mover a paralaxe resolve a sobreposição antiga do check |
| Página Aparelho | OK no layout: título, 2 linhas centralizadas e o check no rodapé. PT e EN |

## DEVOLVER
- **Elemento:** texto das linhas da página Aparelho (`after_pt_*_display_*`).
- **Atual:** "Paralaxe do giroscópio: Ligada" é longo e faz o `unify_fonts` reduzir a fonte da página toda. Em 360x640 a altura das maiúsculas fica em ~7 px, contra ~10 px nas linhas da página principal ("Idioma: Português"): **~70% do tamanho**. "Vibração: Ligada" também encolhe. O mesmo acontece em 640x360. Em EN ("Gyroscope parallax: On") a redução é menor.
- **Esperado:** a mesma fonte da página principal, como você fez no W2.10 ao encurtar "Tela cheia sem bordas" para "Sem bordas". Sugestão: "Giroscópio: Ligado" / "Gyroscope: On", ou "Paralaxe: Ligada" / "Parallax: On".

## Pendente — aparelho
- **Note9: APK trocado.** O aparelho está com um APK instalado às 07:46:59 (o `install -r` do Vitral), por cima do APK de teste do W3.1 da Forja (07:21:54). A Forja precisa saber disso se ainda for medir a memória com o build dela.
- O aparelho tem **bloqueio por PIN** (keyguard secure). O agente não consegue desbloquear, então a conferência da vibração, da página Aparelho e do roteiro do W1.1–W1.3/W2.10 no aparelho depende do usuário desbloquear, ou de "manter tela ligada" com o aparelho já desbloqueado.

## Reenvio (after2, 10:54) — APROVADO
- Rótulo "Inclinação: Ligada" / "Tilt: On". Altura das maiúsculas medida em 360x640: página Aparelho ~10–11 px, igual à página principal ("Idioma: Português", ~11 px no menu). No envio anterior era ~7 px. A fonte da página não encolhe mais, no menu e no Level, PT e EN. **OK.**
- O texto fica dentro do miolo das placas, com margem até as gemas, em 640x360 (Level) e 360x640. **OK.**
- Pendente (com a Forja, APK do tronco): vibração real e página Aparelho no Note9.

## Note9 (08/12): APROVADO — linha Inclinacao presente no Aparelho (APK 17:35, sensores ligados em project.godot) e paralaxe confirmada pelo usuario no aparelho.
