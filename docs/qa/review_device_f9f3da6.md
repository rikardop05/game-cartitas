# Revisão no aparelho — APK decc04b (balão f9f3da6) — Note9, 09/12/2026

Aparelho: Note9 (SM-N9600), paisagem 2960x1440 (4 px/dp), perfil novo (pm clear feito pela Forja), PT.
Capturas: `docs/qa/device_f9f3da6/` (a00–a14 tutorial; b01–b16 dicas; sheet_tips.png; crop_tip_corner.png).
Ref.: `docs/visual-reference/bubble_no_tail/user_target_position.png` (balão sem rabicho no canto sup. esq.).

**Resultado: tutorial APROVADO no aparelho (9/9, PT). Dicas do mascote: parcial (3 de 11 vistas, nenhuma escondida no que foi visto). Interrompido porque o usuário pegou o aparelho; reabertura do app e EN ficam pendentes.**

## 1. Tutorial completo (perfil novo, PT)

| # | Passo | Captura | Placa | Cobre carta/mão/botão? | Texto | Mão (pointer) |
|---|---|---|---|---|---|---|
| 1 | tut_welcome | a02 | canto sup. esq., sem rabicho, 2 linhas + "Toque para continuar" | não | dentro da moldura | n/a |
| 2 | tut_select | a03 | canto, 2 linhas | não | ok | na carta livre inferior dir. (certa) |
| 3 | tut_find_two | a04, a05 | canto, 1 linha | não | ok | na carta certa; muda para a 3ª carta após o toque |
| 4 | tut_trio | a06 | canto, 2 linhas | não | ok | na Zona |
| 5 | tut_zone_full | a07 | canto, 2 linhas | não | ok | na Zona |
| 6 | tut_covered | a08 | canto, 2 linhas | não | ok | numa carta coberta |
| 7 | tut_take_this | a09 | canto, 1 linha | não | ok | na coruja livre (certa) |
| 8 | tut_undo | a10 | canto, 2 linhas | não | ok | no poder Desfazer (certo) |
| 9 | tut_your_turn | a11 | canto, 2 linhas | não | ok | n/a |

- Posição: a placa ficou no canto sup. esq. nos 9 passos (0/9 fora do canto), igual ao PC em 2,05:1 e ao alvo do usuário. Sem rabicho em todos. Largura ~ x 175–790 px na captura reduzida, à direita da seta Voltar, sem tocar nela.
- Sem chave crua de Localizer; textos em PT corretos.
- Nenhuma carta jogável, botão (Pular, pausa, música, poderes) ou a Zona coberta.
- Progressão sem travar: jogada tocando onde a mão apontava. Passo 9: ao tocar a 1ª carta a placa sumiu (a12: lobos limpos, 3 corujas restando, sem placa); depois de limpar as 3 corujas apareceu "Carregando..." (a13) e o jogo entrou direto no Level 1 (a14, "Restam 27 · 7 livres", poderes x3/x3/x2).
- Nit: no passo 8 (a10) a mão do Desfazer cobre parte do rótulo "Desfazer" (só o pointer, esperado).
- Pendente: `tutorial_done` gravado e não reaparecer ao reabrir (aparelho foi retirado antes de eu reabrir o app); fazer em PC já foi coberto na review do PC. EN no aparelho não testado.

## 2. Dicas do mascote no Level 1 (tabuleiro cheio, 27 cartas)

Sem jogar, 16 capturas (~115 s). Vistas:
- 00:03 "Junte 3 na Zona de Limpeza!" — balão colado ao início da Zona (embaixo, sobre os slots 1–3, vazios). Não é no canto; some quando a Zona tem carta (regra aprovada antes).
- 00:23 "Limpe as cartas de cima." (mascot_tip_8)
- 00:56 "Cartas da Reserva voltam." (mascot_tip_3)
- 01:29 "Segurar move 3 cartas à Reserva." (mascot_tip_2)
- Intervalo ~33 s; as 3 de canto: sem rabicho, x≈50–208 dp, y≈3–34 dp, 1 linha, texto dentro da placa (crop_tip_corner.png), nenhuma cobre carta (o canto sup. esq. do Level 1 não tem carta; as cartas ficam a partir de x≈1230 px na captura reduzida).
- Todas as 11 dicas em PT são de 1 linha no canto (localizer.gd:118–128), então nenhuma depende do corte de 2 linhas aqui. A regra "esconde quando cobriria carta" não foi exercitada: faltou tabuleiro com carta sob o canto (9-11 não acessível com perfil novo).
- Não visto neste intervalo: tips 1, 4, 5, 6, 7, 9, 10, 11 (e as contextuais de poder/Zona). Eram necessários ~6 min; tentei, mas o aparelho foi retomado pelo usuário e o script gravou zero quadros úteis (tela do app Xbox).

## 3. Sobre o aparelho
Ao terminar a varredura o Note9 mostrava outro app (Xbox) — alguém usou o aparelho. Parei e apaguei a captura dessa tela (dados pessoais). Não limpei dados nem toquei em "Apagar progresso". Save de teste (perfil novo com tutorial feito e Level 1 aberto) continua no aparelho; a Forja deve restaurar o backup.
