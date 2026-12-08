# Roteiro Note9 - relatorio parcial (Lupa, 08/12/2026 ~13:10)
APK: tronco instalado pela Forja 12:58 (0.1.0 debug, sem W3.1). Aparelho 1440x2960, retrato. Capturas nesta pasta (nNN_*.png).

## Resultado
| Item | Resultado | Evidencia |
|---|---|---|
| 6. Colecao: voltar fecha detalhe, voltar de novo vai ao menu | OK | n06a/b/c |
| 5. Mapa: voltar -> menu | OK | n05 |
| 7. Menu: 1o voltar mostra "Aperte voltar de novo para sair", 2o fecha o app (foco foi ao launcher) | OK | n07a |
| Menu sem "Sair" no Android | OK | n06c, n07a |
| W2.10 Opcoes: sem linha Video (Idioma, Orientacao, Ambiente, Som, Aparelho) | OK | n08a |
| W2.9 Aparelho: so "Vibracao: Ligada/Desligada" legivel; o toggle alterna; a "Inclinacao" NAO aparece (Note9 sem o sensor? confirmar com a Vitral se e esperado) | OK com ressalva | n09a/b/c |
| W2.9 vibracao: toggle gera OneShot 35 ms do pacote (dumpsys vibrator, 13:06:43). Vibracao em trinca no Level NAO testada (nao joguei partida) | parcial | dumpsys |
| 1. Level: voltar abre a pausa (Continuar/Reiniciar/Opcoes/Sair) | OK | n12a |
| 3'. Pausa aberta: relogio parado (00:23 -> 00:23 apos 4 s) | OK | n12a/b |
| 2. Pausa aberta: voltar fecha, jogo retoma (00:24) | OK | n12c |
| 4. Auto-pausa por home | **SUSPEITA DE FALHA, reconfirmar** | n13a/b |

## Item 4 (auto-pausa) - detalhe
1a tentativa: Level com relogio em 00:24, home (~11 s fora), retorno por monkey. Ao voltar o relogio estava em 00:37 (andou ~13 s de parede) e NAO havia pausa aberta; ficou 00:37 estavel depois (n13b), ou seja, ele so voltou a andar/parou? Nas duas capturas 4 s depois o relogio ficou 00:37 (parado), o que sugere que a pausa abriu e fechou, ou que o relogio parou. Inconclusivo.
2a tentativa: com home de ~10 s o processo foi morto em segundo plano (pid mudou) e o app reabriu frio no menu (Level perdido). Em 3a tentativa o adb caiu (a Forja iniciou o export, combinado). Preciso refazer com home de ~3 s e conferir se a pausa abre sozinha e se o relogio nao anda.

## Pendente (aguardando adb liberado pela Forja)
- Reconfirmar auto-pausa (home curto) e cintilacao W3.1 (so no APK com W3.1, que a Forja esta gerando).
- Tela de fim (voltar = Sair), carta de heroi (voltar pula), vibracao em trinca, baloes do mascote em PT, Aparelho/Opcoes em paisagem, Sair da pausa (2 toques).
- Nits vistos: no Level 5 em retrato a linha "Restam 78 . 7 livres" e "3 estrela por mais 1:37" ficam pequenas sobre a moldura (legiveis no aparelho, fonte ~9 dp).

## Retomada 08/12 ~16:55 (APK instalado 12:58, sem W3.1)
Capturas r00..r13 nesta pasta. Nivel 5, paisagem 2960x1440.

### Auto-pausa por home (W1.3)
- Teste cronometrado: relogio 00:40 (16:53:55) -> home 4 s -> volta. Na volta o relogio mostrava 00:43 e **permaneceu 00:43 por 8+ s** (r09_b/c, diff de pixels = 0 entre quadros: o jogo nao redesenha). **Nao aparece o overlay "Pausa"** na volta.
- Ao primeiro toque o quadro volta a andar (00:45) e o relogio segue correndo; o botao de pausa manual abre o overlay normalmente (r11: Continuar/Reiniciar/Opcoes/Sair).
- Leitura: o relogio nao corre em segundo plano (parou ~3 s depois do home; o processo e suspenso pelo Android), mas **a auto-pausa do jogo nao se manifesta**: sem overlay ao voltar e, alem disso, a tela fica **congelada ate o primeiro toque** (nem folhas/tooltips animam). Desvio de W1.3 (esperado: overlay Pausa ao voltar, ou pelo menos quadro vivo). Obs.: o "relogio correu ~13 s" relatado antes nao se reproduziu; o que se reproduz e o quadro congelado sem overlay.

### Inclinacao ausente (W2.9)
- Opcoes -> Aparelho em paisagem (r13): so "Vibracao: Ligada"; sem linha Inclinacao.
- Causa provavel: o APK de 12:58 tem o sonda de 0,5 s do `scripts/core/device_tilt.gd`; o arquivo do tronco agora traz `AVAILABILITY_PROBE_SECONDS := 3.0` (O-28, modificado 16:54, nao commitado). Precisa de novo APK para reconferir.

### Opcoes em paisagem (r12)
Idioma/Orientacao/Ambiente/Ajuda/Som/Aparelho, sem linha Video; versao 0.1.0. Sem corte.

## APK W3.1+limpeza (instalado 16:56:57) — 08/12 ~17:30
- W1.3 auto-pausa por home: **AINDA FALHA**. Nivel 9, relogio 00:21; home 4 s (17:25:33–:38); volta (:44): relogio parado em 00:21, quadro identico por 7 s (diff 0), **sem overlay Pausa**. So volta a andar apos toque no botao de pausa do HUD (t12: 00:23). Capturas t07–t12. Forja: coletar logcat para o Ponte.
- W2.9 Inclinacao: **AINDA AUSENTE** em Opcoes > Aparelho (so "Vibracao: Ligada"), mesmo apos home e volta (t03, t05). O aparelho tem giroscopio/gravidade (dumpsys sensorservice: LSM6DSL Gyroscope, gravity). Hipotese a verificar (Ponte/Vitral): em Godot 4 Android os sensores precisam estar habilitados em project settings `input_devices/sensors/enable_*`; nao ha nenhuma entrada de sensor em project.godot/export_presets.cfg.
- W3.1: fundo do menu (capela) e fase 9 (deserto) sem blocos ETC2 visiveis em 1:1 (t00, t08); cintilacao em movimento nao medida (precisa de 2 capturas do balanco; pendente).
- Achado novo (nit): Opcoes do menu agora tem "Apagar progresso"; apos o 1o toque o texto "Toque de novo para apagar todo o progresso" fica espremido em 3 linhas sobre o botao, ao lado dos botoes ✓/✗ (t01). Cancelei com ✗; progresso intacto.

## APK diag (17:35:01, ClawAndCrown-w31-diag) — 08/12 17:36
- **W2.9 Inclinacao: OK.** Opcoes > Aparelho mostra "Inclinacao: Ligada" acima de "Vibracao: Ligada" (u02). Paralaxe ao inclinar o aparelho: NAO verificada (preciso mexer no aparelho fisicamente; pedir ao usuario).
- **W1.3 auto-pausa por home: CRASH.** Nivel 9, home 17:36:30, volta (monkey) 17:36:39.2. Logcat: `PONTE_PAUSE notif=2015 pause_open=true overlay=false` (17:36:35) → na volta `notif=1004/2016 pause_open=true` e em 17:36:39.373 `ERROR: Parent node is busy setting up children, add_child() failed` em `_build_pause_overlay (level_screen.gd:5371)` ← `_restore_pause_after_background (level_screen.gd:531)` ← `_notification (level_screen.gd:519)`; 34 ms depois `Fatal signal 11 (SIGSEGV) fault addr 0x0 in GLThread` e o processo morre (17:36:40.985). O usuario ve o jogo fechar e o launcher. Causa provavel: o overlay e criado dentro de um _notification (RESUMED/focus) enquanto o pai esta ocupado; usar add_child.call_deferred ou adiar a restauracao um frame. Captura u04_a = launcher (app morto).

## W2.9 Inclinacao + paralaxe — FECHADO (APROVADO) 08/12
Opcoes > Aparelho mostra "Inclinacao: Ligada" (u02, APK 17:35) e o usuario testou a paralaxe das cartas ao inclinar o Note9: OK. Item encerrado.

## W1.3 auto-pausa por home — APROVADO (APK diag2, 17:44:33) 08/12
Nivel 9, relogio 00:05 → home 17:45:20, volta 17:45:25 (4 s fora). Logcat: `notif=2015 pause_open=false` (ao sair) → `notif=1004 pause_open=true overlay=true` (17:45:29.677) sem erro add_child e sem SIGSEGV; app em foco. Tela: overlay "Pausa" aberto (Continuar/Reiniciar/Opcoes/Sair) sobre o tabuleiro, relogio parado em 00:14 (dois quadros 8 s depois: diff 0). Toque em Continuar: relogio retoma (00:14 → 00:17 em 3 s). Capturas v00–v02. Nota: o relogio avancou 5→14 s entre a captura e o home por causa do tempo de leitura; o importante e que parou na volta.
