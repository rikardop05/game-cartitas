# Roteiro - tutorial completo no PC, perfil novo (Lupa)

Inicio so quando o usuario avisar que a mudanca do balao da Trinca entrou (conferir `git log`/`git status`).

## Ambiente
- Godot: `E:/Cartitas/Godot/Godot_v4.7-stable_win64_console.exe` (janela, GPU; nao headless).
- Janela 1480x720 (proporcional ao Note9 2960x1440), paisagem. Opcional 740x360.
- Perfil hermetico: `SB=$(mktemp -d); export APPDATA=$(cygpath -w $SB)` (user:// vazio = primeiro acesso; save real intocado).
- Driver: `docs/qa/tutorial_pc_fresh/drive_tutorial.gd` (le estado, aperta PlayButton, segue cada passo, captura).

## Passos
1. `run1 pt`: menu -> Jogar -> 9 passos (tut_welcome, tut_select, tut_find_two, tut_trio, tut_zone_full, tut_covered, tut_take_this, tut_undo, tut_your_turn) -> tabuleiro limpo -> Nivel 1.
2. Conferir `save.json` no APPDATA: `progress.tutorial_done == true`.
3. `run2 pt` (mesmo APPDATA): Jogar abre Nivel 1, sem tutorial.
4. Repetir `run1`/`run2` em `en` com APPDATA novo.
5. Opcional: 740x360 e portrait 360x640.

## Checklist por passo
- Balao sem rabicho; posicao conforme `docs/visual-reference/bubble_no_tail/user_target_position.png`
  (ATENCAO: o print do usuario circula em vermelho a area superior-esquerda entre voltar/relogio e a moldura do tabuleiro;
  confirmar com o orquestrador se isso marca a posicao NOVA desejada ou a posicao ANTIGA a evitar).
- Texto via Localizer: nenhuma chave crua (`tut_*`, `##`).
- Maozinha/anel (TutorialPaw/TutorialRing) sobre o alvo do passo.
- Placa nao cobre carta jogavel nem botao (voltar, pausa, musica, Pular).
- Progressao sem travar; toque fora do alvo nao pune.
- Fim: tutorial_done gravado; nao reaparece ao reabrir.

## Saida
- Capturas: `docs/qa/tutorial_pc_fresh/NN_<run>_<passo>.png`
- Relatorio: `docs/qa/review_tutorial_pc_fresh.md`; resumo ao Claude Code via `maestri ask`.

## Tamanho da janela (corrigido)
Passar `--window=WxH` DEPOIS dos args do driver (o Game le esse arg de usuario): `-- run1 <out> pt 1480x720 --window=1480x720`.
Verificado: janela 1480x720 e 740x360 (a 1a rodada saiu 16:9 porque `--resolution`/window_set_size eram sobrescritos pelo Game).
Referencia do usuario (confirmado): o circulo vermelho em user_target_position.png e a posicao DESEJADA do balao (canto sup. esq.).
Pendente: refazer tut_find_two, tut_trio, tut_zone_full em 1480x720 (2,05:1), 740x360 e 16:9 quando a Trinca reportar a correcao do c1.
