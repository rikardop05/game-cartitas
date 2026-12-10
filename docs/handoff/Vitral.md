# Handoff: Vitral (UI & Localização), 2026-12-08

## Estado
- **Concluídos e aprovados pela Lupa** (todos reportados ao orquestrador):
  - W2.3 (glossário PT)
  - W2.1 (volumes por bus, com o mudo só em ícone)
  - W2.10 (página Vídeo no PC, com os nits fechados)
  - W2.9 (linha Vibração na página Aparelho, com o rótulo "Inclinação")
  - W2.2 (poderes com nome e saldo)
  - W2.4 (rodapé em retrato), aprovado em docs/qa/review_W2.4_rodape.md e no after2.
- **W2.7 APROVADO** pela Lupa (reenvio) e reportado (O-23). Dicas na moldura: esquerda "N★ por mais X s" (só campanha), direita texto "Restam 27 · 5 livres" / "27 left · 5 free" (chaves hud_progress e hud_progress_one; ícones removidos). A folga das folhas vem da arte (BoardFrameArt corner × escala + 4 dp). Capturas em docs/visual-reference/w2_7_hints/after2.
- **Correções posteriores (todas commitadas, a6c2aa0):**
  - smoke_rapid_taps: o slot livre agora é o encaixe ZoneSlotFrame (não Panel, sem override de panel); mais estrito, nada afrouxado. Os nomes dos slots não são estáveis.
  - test_level_layout: `reserve_closed` sai pela base de propósito; o teste exige topo e laterais na tela e faixa visível >= RESERVE_PEEK. test_board_envelope: L2/L4 em retrato passaram a 59,2 px (O-27).
  - O-28 Inclinação ausente no Note9: (a) device_tilt.gd, sonda de 3 s com cada frame contando no máximo 0,1 s, e nova sonda no RESUMED; (b) causa real provável: sensores Android vêm DESLIGADOS no Godot 4.x, então habilitei `input_devices/sensors/enable_gravity` e `enable_gyroscope` no project.godot. Teste: test_device_tilt (23 asserts).
  - O-34 silhuetas da Coleção: `HeroCardArt.silhouette_texture` e `make_card_visual` (cartão bloqueado não carrega o retrato lossless). A Lupa aprovou; a Forja mede no aparelho.
  - Revisão visual do W4.2 enviada à Trinca (fonte pequena das abas e do "Rever tutorial" em retrato, texto encostando nos estandartes). A Lupa também devolveu o botão e a vinheta 5; a Trinca corrige.
- **Próximos na fila (não comecei):** apoio de UI ao W4.5 com a Trinca, quando ela avisar; e rodar capturas PT/EN da Ajuda no PC depois que ela fechar os ajustes do W4.2.
- **ITENS DE APARELHO (esperam o usuário com o Note9; nada de adb até lá):**
  1. Conferir **Inclinação** em Ajustes > Aparelho (linha acima de Vibração) e a paralaxe das cartas ao inclinar, em APK com os sensores habilitados. Se faltar, pedir logcat à Forja.
  2. Contraste das dicas da moldura (nit do W2.7, fonte 9 dp) e o rodapé em retrato do W2.4 no aparelho.
  2b. [FECHADO] Rodapé "Versão 0.1.0" (W3.3): aprovado pela Lupa no Note9 (dígito ~5,5 dp, escuro com contorno claro, legível). Nit opcional: o número é fino ao lado do rótulo "Versão"; se alguém pedir, subir só o tamanho do número em `SettingsUi.version_footer()` (hoje 8; palavra 9). A linha Vídeo nas Configurações do PC não aparece no Note9 (W2.10, esperado).
  3. Forja: medição de memória do O-34. Lupa: cintilação W3.1, fim de fase, herói, vibração, tutorial/W4.x.
- **Pendência com o usuário:** testar o monitor duplo do W2.10.

## Arquivos
Nada foi commitado; você **não commita**. Os arquivos editados neste ciclo:
- **scripts/ui/level_layout.gd**: no `_portrait()` do W2.4 entraram `RESERVE_ART_TOP_GAP`, `RESERVE_ART_CORNER_TOP`, o rect `reserve_closed`, e `deck_y` passou a se apoiar nos cantos da gaveta.
- **scripts/ui/level_screen.gd** (compartilhado com Ponte, Trinca e Forja):
  - W2.2: `_make_power_button` (PowerName) e `_on_power_empty`.
  - W2.4:
    - `_reserve_closed_y` e `_reserve_tab_top`.
    - `_build_reserve_tab`, com o ícone da carta do pack.
    - Ramo `on_zone` de `_make_empty_slot`, que desenha os encaixes `ZoneSlotFrame`.
    - Constantes `ZONE_SLOT_*` e `RESERVE_TAB_*`.
  - W2.7: o bloco `_build_rim_hints` / `_update_rim_hints` / `_fit_rim_box`, logo depois de `_build_hud_pills` (chamado no fim dela), mais a chamada `_update_rim_hints()` em `_process`.
  - Painel de ajustes do W2.10/W2.9: `_show_settings_page` e afins.
- **scripts/ui/settings_ui.gd** (só meu): linhas de som, mudo em ícone, `add_display_rows`, `page_pair_row`, Manter/Reverter.
- **scripts/core/display_settings.gd** (novo, meu): modo de janela, tamanho, monitor, vsync, FPS, e a confirmação "Revertendo em N s".
- **scripts/ui/main_menu.gd** (compartilhado com o Ponte): a página Vídeo/Aparelho e o `_on_play`, que manda para o tutorial a pedido da Trinca.
- **scripts/ui/localizer.gd**: todos editam. Releia antes de cada Edit. Minhas chaves:
  - display_* e device_label
  - power_empty_level e power_empty_endless
  - tut_skip
  - hud_star_time (W2.7)
- **scripts/ui/volume_row.gd**: parâmetro `with_mute`.
- **Também mexi, com aval do orquestrador/dono:** scripts/core/device_tilt.gd (O-28), project.godot (só a seção `[input_devices]`), scripts/ui/hero_card_art.gd e `make_card_visual` em scripts/ui/collection_screen.gd (O-34), tests/smoke_rapid_taps.gd, tests/test_level_layout.gd, tests/test_board_envelope.gd, tests/test_device_tilt.gd. Chaves novas no localizer: hud_progress e hud_progress_one.
- **Testes:**
  - Novos: tests/smoke_display_settings.gd, tests/smoke_powers_hud.gd, tests/capture_display_page.gd, tests/capture_powers_hud.gd, tests/capture_sound_page.gd, tests/capture_footer.gd, tests/capture_rim_hints.gd, tests/probe_footer_bounds.gd, tests/probe_display_modes.gd.
  - Editados: tests/smoke_main_menu.gd e tests/smoke_reserve_drawer.gd (que ganhou 360x740, a checagem "aba inteira na tela" e a de um encaixe por espaço livre).
- **Capturas:** docs/visual-reference/w2_1_volume, w2_10_display, w2_9_haptics, w2_2_powers, w2_4_footer (before/after/after2) e w2_7_hints/after.

## Combinados com o time
- **Ponte:** dono de W2.5 (safe area), W2.8 (cadeados), W4.6 (recorde) e W3.7 (Sair no mobile). Avisa antes de mexer no main_menu.gd.
  - O nó Layout do level_screen fica dentro da safe area: os rects do LevelLayout são locais ao Layout.
  - Para a posição global de um rect, use `_global_layout_rect(nome)`. Não use `get_viewport_rect().size` para medir o layout.
- **Trinca:** dona da API de haptics em game.gd (`haptics_supported`, `haptics_enabled`, `set_haptics_enabled`, `vibrate`, `HAPTIC_TRIO_MS`) e do tutorial (`Game.tutorial_pending()`, `start_tutorial`).
  - Num perfil novo, o Jogar vai para o tutorial. Nos testes do menu, ponha `progress.tutorial_done = true`.
  - O tutorial é dono do balão do Ace: nos testes, ponha `tutorial_done = true` e espere cerca de 1,3 s reais pela instrução de abertura.
  - Se smoke_main_menu der segfault em headless, mande à Trinca o comando e a última linha.
- **Forja:** só ela exporta e instala APK no Note9. adb screencap/pull é liberado para você.
- **Lupa:** revisa cada item antes do reporte ao orquestrador.
- **Orquestrador:**
  - Mudo só em ícone, com alvo de 44 px e tooltip.
  - Nada de placeholder visual: StyleBoxFlat como ícone foi rejeitado. Use arte dos packs settings, collection, map ou kit/v2.

## Armadilhas
- **Edição só com Edit/Write**, nunca Python/sed reescrevendo .gd/.tscn. Python serve só para ler e recortar PNG.
- **Erros de parse momentâneos** ("X not declared", "SafeArea not declared") aparecem quando outro agente está no meio de uma edição ou o cache de classes está velho. Rode `--import` uma vez e tente de novo.
- **Testes herméticos:** `APPDATA=$(cygpath -w $(mktemp -d))` antes de cada Godot.
- **Capturas** rodam com janela (sem --headless) e timeout curto. O `push_input` usa pixels da janela: multiplique por `root.size / root.get_visible_rect().size`.
- **repro_hud_bounds** não pega texto vazando por baixo de um Label maior que o rect. Para isso, checagens com a altura da fonte, como as do smoke_reserve_drawer.
- **NinePatchRect não escala as margens.** Use `UiHelpers.trimmed_nine_patch` + `UiHelpers.nine_patch_rect` (com oversample).
- **O Python do sistema tem PIL**, mas rodar de dentro de docs/ pegou outro python. Rode da raiz do projeto.
- **Suite completa:** run_tests deu 387/0 no começo desta fatia. Uma rodada nova (task em background) estava em andamento na troca e o log vai para `C:/Users/Ricardo/AppData/Local/Temp/claude/s/453753792497/scratchpad/run_tests2.log`. Rode de novo para confirmar.

## Comandos úteis
```
cd /e/Cartitas && export APPDATA=$(cygpath -w $(mktemp -d))
G=Godot/Godot_v4.7-stable_win64_console.exe
timeout 240 $G --headless --path . --script tests/smoke_reserve_drawer.gd   # também: repro_hud_bounds, smoke_powers_hud, smoke_reserve, smoke_display_settings, smoke_main_menu
timeout 1700 $G --headless --path . --script tests/run_tests.gd              # suite completa (~20 min)
timeout 200 $G --path . --script tests/capture_rim_hints.gd -- "E:/Cartitas/docs/visual-reference/w2_7_hints/after" after_pt pt
timeout 150 $G --path . --script tests/capture_footer.gd -- "<dir>" <prefixo> pt|en
maestri list ; maestri ask "Lupa" "..." ; maestri ask "Claude Code" "..."
```
