# Claw & Crown — Plano: Relatório de QA de 05/12/2026

> Plano de execução para o relatório de qualidade de Emanoel Rosa Barros. O relatório original está em `docs/qa/Relatorio-ClawAndCrown-2026-12-05.pdf` e o texto extraído em `.txt` na mesma pasta.
> Base de código: branch `feat/fantasy-ui-ambient` (PR #7), commit `eb3878b`.
> Status: **aprovado para execução** em 08/12/2026.

## 1. Contexto

O relatório testou builds de 05/12: a demo de PC tinha 188 MB e o APK 110 MB. Desde então entraram o clima ambiente, os packs de Settings/Collection/Mapa, o novo enquadramento dos heróis, a tela de loading localizada e a revelação nova da Hero Card. Por isso, cada item abaixo traz o **status conferido no código atual**:
- **VÁLIDO:** continua acontecendo.
- **REPRODUZIR:** a hipótese do relatório não bate com o código; o primeiro passo é reproduzir na build atual.
- **RESOLVIDO:** já mudou desde o teste.

## 2. Decisões do usuário (08/12/2026)

| # | Decisão |
|---|---|
| D1 | **Memória:** os heróis continuam **lossless**, porque a qualidade dos personagens é prioridade. O resto é comprimido (ETC2/ASTC/VRAM): fundos de cena e de carta, atlas de ambiente, kit de UI e mapa. |
| D2 | **Termos em inglês:** **traduzir** para PT, com o EN mantido no idioma inglês. Glossário PT em §5. |
| D3 | **Escopo da "demo": opção (a).** O build de PC continua com as **15 fases e o Endless liberados**; só deixa de se chamar "demo" (W3.9). |
| D4 | **Onda 4** (tutorial, combos e tela de resultado) **entra neste ciclo**. |
| D5 | O restante segue a recomendação do orquestrador, descrita neste documento. |

## 3. Regras permanentes (valem para todos os agentes)

- **Sem regressão.** Cada mudança visual traz captura de antes e depois em paisagem 640x360 e retrato 360x640. Quando o layout depender de altura, inclui também 360x800 e 740x360 (o aspecto do Note9). Telas com texto são capturadas em PT e EN.
- **Revisão visual.** O revisor compara as capturas com a referência (print do usuário ou preview do pack). O orquestrador analisa antes de reportar e devolve o que não estiver proporcional.
- **Sem condicional por número de Level** (ADR-0001). Diferenças por herói, carta ou cena vão em **dado**: JSON do Level, `HeroRoster`, `AmbientProfile`, `MapArt`.
- **Edição de projeto só com Edit/Write.** Nada de Python ou sed reescrevendo `.gd`/`.tscn`. Scripts em `tools/` servem só para **gerar asset novo**.
- **Textos só pelo `Localizer`.** Nada de texto em inglês gravado na arte.
- **Nada de placeholder visual.** Tudo usa a arte dos packs (`assets/ui/settings`, `collection`, `map`, `kit/v2`). Se faltar arte, o item é listado como pedido de asset e não se improvisa com StyleBoxFlat.
- **Git:** agentes **não commitam** e **não revertem** trabalho alheio. O orquestrador commita depois da bateria. `.codex/`, `.skills.json` e `tools/__pycache__/` nunca entram. Push só com pedido do usuário.
- **Bateria hermética** `bash tools/run_battery.sh` antes de cada commit de onda. Ajuste só visual pode rodar apenas os smokes da área, se o usuário autorizar.
- **Teste em aparelho:** Note9 (SM-N9600) por adb via Wi-Fi (`adb connect <ip>:5555`). O cabo cai, então rode `adb tcpip 5555` com o cabo conectado uma vez. Para capturar, use `screencap` para um arquivo no aparelho e depois `pull` (com `MSYS_NO_PATHCONV=1` no Git Bash).
- **Permissão negada:** se uma ação de um agente for negada, isso é reportado ao usuário. Não se contorna.

## 4. Ondas de trabalho

Cada item tem: **status**, **critério de aceite** e **papel dono** (ver §6).

### Onda 0 — Verificação (curta, antes de codar)

| ID | Item | Status | Critério de aceite | Dono |
|---|---|---|---|---|
| W0.1 | Reproduzir o soft-lock da tela de **derrota** (relatório §5.2) na build atual, no Note9 e no PC. Testar também a vitória. | REPRODUZIR: o código não usa `get_tree().paused` | Achado documentado: reproduziu (com causa) ou não reproduziu (com evidência) | Fluxo & Input + QA |
| W0.2 | Reproduzir o **clique no mapa no PC** (§5.3) na demo atual. Testar clique instantâneo (sem movimento entre o press e o release), duplo clique, touchpad e clique com micro-movimento. | REPRODUZIR: o mapa foi refeito e lê mouse | Idem | Fluxo & Input + QA |
| W0.3 | Fase 1 cortada no mapa em retrato (§7.8), num aparelho 20:9 (simular 1220x2712 / 360x800). | Provavelmente RESOLVIDO (mapa novo) | Captura com as fases 1–3 inteiras na posição inicial | QA |
| W0.4 | Medir a **memória** no Note9: `dumpsys meminfo` (PSS e Graphics) no menu, numa fase com ambiente e na Coleção. | Baseline do relatório: 354 MB PSS / 177 MB gráficos | Tabela de baseline salva em `docs/qa/` | Build & Performance |

### Onda 1 — Bloqueadores e pausa (P0)

| ID | Item | Status | Critério de aceite | Dono |
|---|---|---|---|---|
| W1.1 | **Menu de pausa**: botão no HUD, ESC no PC e voltar do Android. Opções: Continuar / Reiniciar / Opções / Sair. Reiniciar e Sair pedem confirmação. Visual dos packs: placa de título, botões do menu e painel com a mesma linguagem do Settings. O relógio para. | VÁLIDO | Abre e fecha em todas as telas de Level. Relógio pausado. Funciona com toque, mouse, teclado e voltar do Android. Duas orientações, PT/EN | Fluxo & Input |
| W1.2 | **Voltar do Android não fecha o app**: desligar `quit_on_go_back` e tratar `NOTIFICATION_WM_GO_BACK_REQUEST` por tela. No Level abre a pausa. No mapa, Coleção e Settings volta uma tela. No menu pede confirmação para sair. | VÁLIDO: o Godot sai por padrão | Nenhum voltar fecha o app sem confirmação. O Endless continua registrando o recorde | Fluxo & Input |
| W1.3 | **Pausa automática** ao perder o foco ou ir para segundo plano: abre o menu de pausa, não só congela o relógio. Ao voltar, o jogo fica pausado até o jogador tocar em Continuar. | Parcial: hoje só pausa o relógio | Sair para a home e voltar mostra a pausa | Fluxo & Input |
| W1.4 | Correção da **derrota/vitória**, se o W0.1 reproduzir. | Depende do W0.1 | Tentar de novo reinicia, Sair volta ao mapa, por toque, teclado e gamepad | Fluxo & Input |
| W1.5 | Correção do **clique no mapa no PC**, se o W0.2 reproduzir. | Depende do W0.2 | Clique em nó desbloqueado abre o Level com mouse e touchpad. O teclado navega entre os nós | Fluxo & Input |

### Onda 2 — Conforto e clareza (P1/P2/P3 de UI)

| ID | Item | Status | Critério de aceite | Dono |
|---|---|---|---|---|
| W2.1 | **Volume por categoria**: buses Master, Música, Efeitos e Ambiente. A camada de ambiente passa a tocar no bus Ambiente. Sliders rotulados com o visual atual da `VolumeRow`, mudo que preserva os valores e Restaurar padrão. Tudo salvo em settings. | VÁLIDO (um slider só) | Cada bus é ajustável e persiste. Os painéis do menu e do Level ficam iguais. Retrato 360x640 sem corte | UI & Localização |
| W2.2 | **Poderes com nome e saldo**: rótulo curto (Segurar/Desfazer/Embaralhar) ou tooltip no PC, saldo visível e aviso de como ganhar mais quando o saldo é zero. | VÁLIDO | Os rótulos são legíveis nas duas orientações. Com saldo zero o poder fica claramente desabilitado e mostra o motivo | UI & Localização |
| W2.3 | **Padronizar o PT** conforme o glossário em §5, em todo o `localizer.gd`, inclusive no texto da Ajuda. | VÁLIDO | Nenhum termo em inglês nas strings PT, exceto nomes próprios e o título do jogo | UI & Localização |
| W2.4 | **"x0" cortado no rodapé em retrato** e **Reserva vazia ocupando 1/5 da tela** (§7.9 e §7.10). | VÁLIDO (visto nas capturas) | Nada fora da tela em 360x640, 360x740 e 360x800. A Reserva vazia não desperdiça espaço | UI & Localização (layout) |
| W2.5 | **Safe area / notch** nas duas orientações. Na paisagem o recorte fica na lateral. | VÁLIDO | Nenhum elemento interativo sob o recorte. Testar com `DisplayServer.get_display_safe_area()` | UI & Localização (layout) |
| W2.6 | **Feedback de carta bloqueada**: shake curto e som seco. Dica "carta coberta" só nas primeiras vezes. | VÁLIDO | Tocar numa carta coberta sempre dá feedback, sem penalizar o jogador | Gameplay & Tutorial |
| W2.7 | **Dica de tempo para a próxima estrela** no HUD (ex.: "12 s para 2★") e **progresso da fase**: cartas restantes e espaços livres na Zona de Limpeza. Ambos discretos. | VÁLIDO | Visível sem poluir o HUD nas duas orientações | UI & Localização |
| W2.8 | **Requisito do Endless e de "Níveis 16–30"** explicado ao tocar no cadeado. | VÁLIDO | Tocar no cadeado mostra o que falta | UI & Localização |
| W2.9 | **Haptics** no mobile (vibração leve na trinca), com opção nas Configurações. | VÁLIDO | Liga/desliga persistente. Nada acontece no PC | Gameplay & Tutorial |
| W2.10 | **Opções de exibição no PC**: janela ou tela cheia, vsync e limite de FPS, lembrados entre sessões. Taxa 30/60 e 90/120 Hz quando o aparelho suportar. | VÁLIDO | As opções só aparecem onde fazem sentido. Ficam salvas | Fluxo & Input |

### Onda 3 — Build, memória e distribuição

| ID | Item | Status | Critério de aceite | Dono |
|---|---|---|---|---|
| W3.1 | **Compressão de texturas** (D1): VRAM ETC2/ASTC em fundos de cena e de carta, atlas de ambiente, kit de UI e mapa. **Heróis e expressões continuam lossless.** Reduzir a resolução de UI pela regra 4x do Note9. Ícone com tamanho adequado. | VÁLIDO | Memória gráfica no Note9 bem abaixo do baseline do W0.4. Sem perda visível (o revisor compara) | Build & Performance |
| W3.2 | **Limpeza do pacote**: excluir `.skills.json`, `opencode.json`, `build/icon.ico`, `.codex/` e similares no `exclude_filter` dos 3 presets. Conferir o índice do PCK. | VÁLIDO (conferido) | Nenhum artefato de dev no APK nem no PCK | Build & Performance |
| W3.3 | **Versão única** nos dois builds, com uma fonte só (ex.: `project.godot` `application/config/version`), e versão visível no rodapé das Configurações. | VÁLIDO (1.0.0.0 × 0.1.0) | Os dois builds e a tela mostram o mesmo número | Build & Performance |
| W3.4 | **Chave de release** do Android (keystore própria, fora do repo, senha por variável de ambiente) e roteiro de assinatura. | VÁLIDO (debug) | APK assinado com release e `apksigner verify` OK. Instruções em `docs/` | Build & Performance |
| W3.5 | **Save versionado**: campo `version`, migração e backup/rollback quando o save corromper. | VÁLIDO | Save corrompido restaura o backup em vez de zerar o progresso | Build & Performance |
| W3.6 | **Fallback do gerador de tabuleiro**: tabuleiro determinístico e mensagem amigável quando as N tentativas falharem. | VÁLIDO | Nunca aparece erro cru ao jogador | Gameplay & Tutorial |
| W3.7 | **"Sair" oculto no mobile.** | VÁLIDO | Android/iOS sem o botão Sair. No PC ele continua | UI & Localização |
| W3.9 | **Tirar "demo" do build de PC** (D3): nome do executável, `product_name`/descrição do preset Windows ("Cartitas Infinity demo") e saída do `tools/export_demo.sh`, mantendo os atalhos de simulação. O conteúdo continua completo. | VÁLIDO | Executável e metadados sem "demo". O script continua funcionando, inclusive os `.cmd` | Build & Performance |
| W3.8 | **Avaliar armeabi-v7a** (32 bits): custo em APK × alcance. | A avaliar | Recomendação escrita. Só implementa se o usuário aprovar | Build & Performance |

### Onda 4 — Profundidade (D4)

| ID | Item | Status | Critério de aceite | Dono |
|---|---|---|---|---|
| W4.1 | **Tutorial interativo** de 60–90 s na primeira execução (selecionar → formar trinca → usar poder), que dá para pular e reabrir pela Ajuda. Usa o mascote e os balões existentes. Spec antes de codar: `docs/spec-tutorial.md`. | VÁLIDO | Um jogador novo completa a primeira trinca guiado. Pular funciona. Não aparece de novo depois de concluído | Gameplay & Tutorial |
| W4.2 | **Aba "Como jogar"** na Ajuda, com exemplos curtos animados. | VÁLIDO | Ajuda com as abas Regras e Como jogar, visual do pack | Gameplay & Tutorial + UI |
| W4.3 | **Dicas do mascote por inatividade ou erro**, aproveitando as dicas que já existem. | VÁLIDO | Dica aparece após N s parado ou após um erro, sem spam | Gameplay & Tutorial |
| W4.4 | **Combos por velocidade**: janela de 6–8 s, multiplicador x1→x5, som com pitch subindo e popup "COMBO x3". Aproveita o combo burst e o screen shake que já existem. Spec: `docs/spec-combos-results.md`. | VÁLIDO | O combo aparece e soma. Não altera as estrelas por tempo (ver W4.5) | Gameplay & Tutorial |
| W4.5 | **Tela de resultado detalhada**: tempo, combos, bônus de precisão (sem poderes, primeira tentativa, mesa limpa) e **medalha bônus separada das 3★**, para não invalidar recordes. | VÁLIDO | A tela de vitória mostra os detalhes no visual dos painéis de vitória atuais | Gameplay & Tutorial + UI |
| W4.6 | **Meta-progressão leve**: estrelas por nó no mapa (já existem; conferir) e recorde local por Level. Desafio diário, conquistas e economia/loja (§7.14 e §7.16) ficam **fora deste ciclo**. | Parcial | Recorde por Level visível no mapa ou no detalhe | UI & Localização |

### Fora do ciclo (registrado)
- Modo daltonismo, escala de fonte e navegação completa por gamepad (§7.13). Feedback ao toque ≥ 44 px já é regra das telas novas.
- Desafio diário, conquistas, loja e skins (§7.14 e §7.16).
- Espanhol (§7.15).
- Build do Godot com módulos removidos para reduzir os ~71 MB do `libgodot_android.so`.
- Assinatura do executável do PC (precisa de certificado de code signing).

## 5. Glossário PT (D2)

| EN (mantém no idioma inglês) | PT |
|---|---|
| Clearing Zone | Zona de Limpeza |
| Reserve | Reserva |
| Support Deck(s) | Baralho(s) de Apoio |
| Hold | Segurar |
| Undo | Desfazer |
| Refresh | Embaralhar |
| Powers | Poderes |
| Endless | Infinito |
| Hero Card | Carta de Herói |
| Level | Nível |

Atualizar também `CONTEXT.md` (glossário de domínio) com os termos PT, e o texto da Ajuda.

## 6. Time e papéis (reinício com contexto limpo)

| Papel | Escopo | Ondas |
|---|---|---|
| **Orquestrador** | Planeja, delega, analisa as entregas contra a referência antes de reportar, roda a bateria, commita, exporta e testa no aparelho | Todas |
| **Fluxo & Input** | Pausa, voltar do Android, auto-pausa, derrota/vitória, mapa no PC, opções de exibição | 0, 1, W2.10 |
| **UI & Localização** | Volumes, poderes, glossário PT, layout em retrato (x0, Reserva), safe area, dicas no HUD, cadeados, Sair no mobile, meta leve | 2, W3.7, W4.6 |
| **Build & Performance** | Medição de memória, compressão, limpeza do pacote, versão, keystore, save, armeabi-v7a | W0.4, 3 |
| **Gameplay & Tutorial** | Feedback de carta coberta, haptics, fallback do gerador, tutorial, combos, tela de resultado | W2.6, W2.9, W3.6, 4 |
| **Revisor Visual / QA** | Revisa cada captura contra a referência. Reproduz bugs (W0.x) e roda o roteiro no aparelho | Todas |

Ordem sugerida: Onda 0 → Onda 1 (com a Onda 3 em paralelo, porque são arquivos diferentes) → Onda 2 → Onda 4. Specs da Onda 4 começam cedo, em paralelo, pelo dono de Gameplay.

## 7. Pendências de decisão

- **P-1 (D3) — escopo da "demo": RESOLVIDO em 08/12/2026, opção (a).** Tudo continua liberado; o build só deixa de se chamar "demo" (W3.9).
- **P-2 — arte de balão de fala.** O balão "Junte 3 na Zona de Limpeza!" e os balões do mascote ainda são desenhados por código. Falta arte (balão com rabicho, esticável na horizontal). Se a arte chegar, entra na Onda 2.

## 8. Rastreabilidade com o relatório

| Relatório | Plano |
|---|---|
| §5.1 voltar Android | W1.1, W1.2 |
| §5.2 derrota travada | W0.1, W1.4 |
| §5.3 mapa no PC | W0.2, W1.5 |
| §6.1 volume | W2.1 |
| §6.2 memória | W0.4, W3.1 |
| §6.3 tutorial | W4.1–W4.3 |
| §6.4 combos/resultado | W4.4, W4.5 |
| §6.5 pausa | W1.1, W1.3 |
| §6.6 fullscreen/vsync/FPS | W2.10 |
| §6.7 poderes | W2.2 |
| §7.8 fase 1 cortada | W0.3 |
| §7.9 x0 · §7.10 reserva | W2.4 |
| §7.11 notch | W2.5 |
| §7.12 haptics | W2.9 |
| §7.13 acessibilidade | Fora do ciclo |
| §7.14 meta | W4.6 (parcial) |
| §7.15 PT | W2.3, §5 |
| §7.16 economia | Fora do ciclo |
| §8.17 carta bloqueada | W2.6 |
| §8.18 progresso da fase | W2.7 (junto com a dica de estrela) |
| §8.19 dica de estrela | W2.7 |
| §8.20 Endless/16–30 | W2.8 |
| §8.21 versão no menu | W3.3 |
| §8.22 Sair no mobile | W3.7 |
| §8.23 contador da coleção | RESOLVIDO (já mostra x/15) |
| §8.24 60/120 Hz | W2.10 |
| §10 build/riscos | W3.2–W3.8 |
