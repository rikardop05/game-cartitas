# Handoff — Lupa (Revisor visual / QA) — 08/12/2026 12:40

## Estado
- Papel: só revisa e reproduz. **Nunca edita o projeto.** Cria arquivos só em `docs/qa/`, pastas de captura e este handoff. Não commita.
- Revisões entregues (todas em `docs/qa/`):
  - W0.1/W0.3 (W0, aparelho): `w0/W0_REPORT_Note9.md`. A tela de derrota travada não se reproduz; o W0.3 foi resolvido pelo Ponte (`_focus_span_x`).
  - W1.1–W1.3 pausa (Ponte): visual APROVADO; **falta o roteiro no Note9**.
  - W1.4/W1.5 (Ponte): APROVADO.
  - W2.1 volume (Vitral): APROVADO. Pendência de captura, sem bloqueio: estado mudo ativo, PT 360x640.
  - W2.2 poderes com nome (Vitral): APROVADO, 2 nits.
  - W2.3 glossário: APROVADO.
  - W2.4 rodapé (Vitral): APROVADO no reenvio (after2).
  - W2.6+W2.9 bloco 1 (Trinca): balão APROVADO; **falta a captura no meio do tremor** (o 1_wiggle saiu depois do tween). Pedido feito à Trinca; revisar quando chegar.
  - W2.9 haptics (Vitral): APROVADO (rótulo "Inclinação"/"Tilt"); falta o aparelho.
  - W2.10 vídeo (Vitral): APROVADO; falta no Note9 conferir que a linha Vídeo não aparece. Monitor duplo não testado.
  - W3.1 compressão r1 e r2 (Forja): APROVADO; no Note9, conferir que o fundo do menu (que balança) não cintila sem mipmaps e que não há blocos ETC2 no céu.
  - Logo do menu em retrato (Vitral): APROVADO.
- **Item em andamento: roteiro no Note9.** Esperando a Forja avisar que o APK do tronco foi instalado. **Não usar adb antes do aviso** (ela mede memória do W3.1). O roteiro está em `docs/qa/note9_roteiro/ROTEIRO.md`: W1.1–W1.3, W2.10, W2.9, balões do mascote em PT e cintilação do W3.1. As capturas vão na mesma pasta; o resultado vai num relatório nessa pasta e no `review_*` de cada item.
- Fila: Note9 → reenvio da Trinca (tremor) → próximas entregas que chegarem.

## Arquivos
- Meus, não commitados: `docs/qa/review_*.md`, `docs/qa/w0/*` (capturas, logcat, `capture_map_w03.gd`, que é script de QA, não do jogo), `docs/qa/note9_roteiro/ROTEIRO.md` e este arquivo.
- Capturas dos outros: `docs/visual-reference/<item>/{before,after,after2}`. As da Forja ficam no worktree `E:/Cartitas_w31/docs/visual-reference/w3_1_compression_r*`.

## Combinados com o time
- Só a **Forja** exporta e instala APK no Note9. Peça a ela; não instale.
- O export headless da Forja consulta o adb. Antes de usar o adb, combine com ela, porque um derruba o outro (o adb daemon já caiu no meio de uma sequência de toques).
- O Note9 tem PIN. Se travar, peça ao usuário para destravar; não contorne.
- O veredito vai sempre para quem entregou **e** para o "Claude Code" (orquestrador), com `maestri ask --batch '{"X":"...","Claude Code":"..."}'`. O `ask` costuma dar timeout em segundo plano, mas a mensagem chega.
- Formato da saída: APROVADO ou uma lista de desvios (elemento, medida atual, medida esperada, arquivo). Compare sempre com a referência e com o before; meça, não só olhe.

## Armadilhas
- Menu e settings: o fundo balança e há folhas animadas, então o diff de pixel nunca dá zero. Antes de acusar mudança, teste deslocamento de ±1–3 px.
- Ao avaliar uma captura de animação (tremor, brilho), confirme pelo diff que o quadro pegou o meio da animação.
- Capturas a 1.5x/2x: converta as medidas para dp dividindo pela escala (ex.: arquivo de 720 de largura = 360 dp ×2).
- Os prints de diagnóstico do Godot sujam a saída: rode com APPDATA isolado para não tocar no save real.
- No Git Bash, `cd` não persiste entre chamadas; use caminhos absolutos. Scripts Python vão no scratchpad (heredoc com regex quebra).

## Comandos úteis
- adb: `ADB=/c/Users/Ricardo/AppData/Local/Android/Sdk/platform-tools/adb.exe; $ADB connect 192.168.15.2:5555`
  - captura: `MSYS_NO_PATHCONV=1 $ADB -s 192.168.15.2:5555 shell screencap -p /sdcard/lupa_cap.png && MSYS_NO_PATHCONV=1 $ADB -s 192.168.15.2:5555 pull /sdcard/lupa_cap.png <destino>`
  - teclas: `shell input keyevent 4` (voltar), `3` (home), `224`/`223` (acender/apagar); `shell input tap X Y`.
  - APK instalado: `shell dumpsys package <pacote> | grep lastUpdateTime`; logs: `logcat -c` e `logcat -d`.
- Captura no PC (save isolado): `APPDATA=<scratch> ./Godot/Godot_v4.7-stable_win64_console.exe --path . --script docs/qa/w0/capture_map_w03.gd`.
- Medidas: PIL (diff com limiar 40, bbox, PSNR, crop ampliado com NEAREST, FIND_EDGES para serrilhado).

## Atualizacao 08/12 ~13:20 (PAUSA do time pedida pelo usuario)
- Revisoes novas: W2.6 tremor APROVADO (`review_W2.6_tremor.md`); W2.7 dicas na moldura: devolvido e reenvio APROVADO (`review_W2.7_hints.md`); W4.1 tutorial (Trinca): DESVIOS (placa Pular cortada na paisagem e encostada no icone de musica em retrato; placa cobre carta alvo no passo 2 em 360x640; 3 nits) em `review_W4.1_tutorial.md`. Reenvio da Trinca pendente.
- Roteiro Note9: PARCIAL em `docs/qa/note9_roteiro/RELATORIO_parcial.md`. OK: voltar (Colecao/Mapa/Menu), aviso+fechar, pausa por voltar, relogio parado, sem Video, Aparelho com Vibracao. Suspeita a reconfirmar: auto-pausa por home (usar home de ~3 s; com ~10 s o processo e morto). Inclinacao nao aparece no Note9.
- Falta no aparelho: auto-pausa, W3.1 (cintilacao), tela de fim, carta de heroi, vibracao em trinca, baloes PT, paisagem, Sair com 2 toques.
- A Forja estava exportando o APK W3.1 (derrubou o adb). NAO usar o adb ate ela avisar que instalou e o orquestrador liberar. Coordenadas no Note9 (1440x2960): Iniciar (725,1662), Opcoes (736,1915), nivel 5 no mapa (736,2001); capturas via /tmp/cap.sh (recriar: screencap + pull com MSYS_NO_PATHCONV=1 para E:/ ...).

## Atualizacao 08/12 ~17:00 (retomada)
- Roteiro Note9 rodado com APK 12:58: W1.3 DESVIO (sem overlay Pausa ao voltar de home 4 s; quadro congelado ate o 1o toque), Inclinacao ausente (sonda 0,5 s do APK velho), Opcoes paisagem OK, sem Video. Detalhe: `docs/qa/note9_roteiro/RELATORIO_parcial.md` (secao "Retomada").
- Vitral entregou O-28 (device_tilt.gd, sonda 3 s + nova sonda no resume). Conferir em APK novo da Forja: abrir a frio, Opcoes > Aparelho deve mostrar Inclinacao acima de Vibracao; se faltar, home e voltar e reabrir. Tambem: W3.1, fim de fase, heroi, vibracao em trinca, e rever W1.3.
- adb caiu no fim (Forja provavelmente exportando). Avisei Forja/orquestrador que o aparelho esta livre.
- Pendentes: reenvio W4.1 da Trinca e fatia do Ponte (W2.8, W4.6, W3.7, W2.5; Ponte gera os before). Nada chegou ainda.

## Atualizacao 08/12 ~17:45
- Note9 (APK 16:56 W3.1+limpeza): W1.3 auto-pausa por home AINDA FALHA (sem overlay Pausa, quadro congelado; Forja colhe logcat p/ Ponte); Inclinacao ausente -> Vitral habilitou `input_devices/sensors/enable_gravity/gyroscope` em project.godot; conferir em APK NOVO: Opcoes > Aparelho com "Inclinacao" acima de Vibracao e paralaxe das cartas ao inclinar. W3.1: sem ETC2 visivel; cintilacao em movimento ainda nao medida. Cuidado: Opcoes do menu tem "Apagar progresso" (2 toques); coords de Opcoes mudaram — olhar a captura antes de tocar. Detalhe: docs/qa/note9_roteiro/RELATORIO_parcial.md.
- Revisoes: fatia do Ponte (W2.5/W3.7 OK; W2.8/W4.6 devolvidos), W4.2 Trinca (DESVIOS: Rever tutorial sobre faixas, vinheta 5 vazia) em docs/qa/.
- Pendentes: reenvio W4.1/W4.2 da Trinca, reenvio W2.8/W4.6 do Ponte, APK novo (Inclinacao), W1.3 apos correcao do Ponte, fim de fase, carta de heroi, vibracao em trinca, cintilacao W3.1 em movimento.
- 08/12: W2.9 Inclinacao + paralaxe FECHADO/APROVADO no Note9 (usuario testou a paralaxe). Restam no roteiro: W1.3 (crash na volta, aguarda APK do Ponte), cintilacao W3.1 em movimento, fim de fase, carta de heroi, vibracao em trinca.
- 08/12 17:46: W1.3 auto-pausa por home APROVADO no Note9 (APK diag2): Pausa aberta, relogio parado, sem crash, Continuar retoma. Restam: cintilacao W3.1 em movimento, fim de fase, carta de heroi, vibracao em trinca.

## Atualizacao 08/12 ~18:00 — usuario saiu com o Note9: NADA de adb ate ele voltar
Lista de itens de aparelho para depois (Lupa): cintilacao W3.1 em movimento (menu/Colecao), tela de fim de fase (voltar = Sair), carta de heroi (voltar pula animacao), vibracao em trinca em partida real, tutorial W4.1 / W4.x no aparelho, baloes PT do mascote, Sair com 2 toques. Forja: medicao de memoria O-34. Fechados no aparelho: W1.3 (diag2), W2.9 Inclinacao+paralaxe, back/pausa/Video.
Revisoes fechadas hoje: W2.5/W2.8/W3.7/W4.6 (Ponte), O-34 (Forja), W2.6, W2.7. Devolvidos aguardando reenvio da Trinca: W4.1, W4.2.

## Estado final da etapa PC (08/12, apos commit a6c2aa0) — PAUSA ate o usuario voltar com o Note9
**Aprovado nas capturas (PC):** W1.3, W2.9 (aparelho), W2.5, W2.8, W3.7, W4.6, O-34, W3.6 (2 nits), W4.1 (2 nits), W4.2 (checagem parcial), W4.4 (2 nits), W4.3, W4.5. Reviews em docs/qa/review_*.md; roteiro parcial em docs/qa/note9_roteiro/RELATORIO_parcial.md.
**Nits residuais (nao bloqueiam):** recapturar after_map_lockhint_640x360_left_pt.png (rotulo solto, Ponte); W4.2: conferir "Rever tutorial" nas demais capturas; W4.4: lasca de balao em 740x360 x5 e contraste do rotulo em retrato; W4.5: nit 3 de folga em 640x360; W4.3 so 8 de 24 capturas conferidas uma a uma.
**Itens de APARELHO (so depois que o usuario devolver o Note9 e a Forja liberar; Forja primeiro para medicao O-34; so a Forja exporta/instala APK; se travado por PIN, pedir ao usuario):**
1. Cintilacao W3.1 em movimento (menu/Colecao).
2. Fim de fase (voltar = Sair) e carta de heroi (voltar pula animacao; hero card espera o fim da contagem do W4.5).
3. Vibracao em trinca numa partida real; combo W4.4: lasca do balao, pitch, shake, janela de 7 s, placa com Zona cheia.
4. Tutorial W4.1/W4.x no aparelho; baloes do mascote em PT (W4.3).
5. W4.5: contagem do tempo, pop da medalha, toque nos botoes com o cartao por cima.
6. Sair com 2 toques; Android back no painel de erro W3.6 e no tabuleiro de fallback.
7. Opcionais: W2.1 mudo PT 360x640; W2.7 singular "1 livre".

## 09/12 — Note9 voltou; Forja usa primeiro (export + instalacao 02bad10 + medicao A/B, ~40-60 min)
- NAO usar adb ate a Forja avisar "aparelho livre". IP novo: 192.168.15.11:5555 (o .2 nao responde). Nunca rodar `adb kill-server`.
- Depois: rodar a lista de aparelho (secao "Estado final da etapa PC") + rodape W2.4, contraste das dicas da moldura, placa da pausa sem engrenagem, rabicho do balao no tutorial, medalha/resultado. Vereditos ao orquestrador; desvios ao dono de cada item.

## 09/12 — resumo do dia (PC e aparelho)
- Aparelho 92c8aae (docs/qa/review_device_92c8aae.md): balao do mascote some com Zona 1/2/4 cartas = APROVADO; rodape 0.1.0 legivel (~5.5 dp) = APROVADO. Nao verificado: balao volta apos esvaziar a Zona; 5/7 cartas.
- Tutorial no PC, perfil novo (docs/qa/review_tutorial_pc_fresh.md, driver em docs/qa/tutorial_pc_fresh/drive_tutorial.gd, `--window=WxH`): r1 desvio (placa cobria c1) -> r2 (3 linhas estouravam em 1280x720) -> r3 APROVADO. Artefato: retangulo escuro = ClockShadow nao escondido no tutorial (level_screen.gd:4609; dono Trinca). Placa sai do canto: 1280x720 PT 5/9, EN 6/9; 1480x720 e 740x360 0/9.
- Proxima tarefa (APK decc04b): tutorial completo no Note9 com perfil novo + dicas do mascote em tabuleiro cheio; Forja faz backup/limpa/restaura o save. Capturas em docs/qa/device_f9f3da6/, relatorio docs/qa/review_device_f9f3da6.md. So usar adb apos "aparelho livre". Ao final avisar a Forja para restaurar o save.
