# Registro do orquestrador — 08/12/2026 (usuário ausente por ~5 h)

O usuário autorizou seguir todas as etapas possíveis na direção já definida. Quando algo precisar de decisão, o orquestrador escolhe o que tem mais relação com o projeto e registra aqui, para o usuário revisar e mudar se quiser.

## Decisões tomadas pelo orquestrador
| # | Hora | Tema | Decisão | Por quê |
|---|---|---|---|---|
| O-1 | antes | P3: música na pausa | Abaixar 8 dB no bus Música, sem gravar em settings | Padrão comum em jogos mobile e não mexe no valor do jogador |
| O-2 | antes | Slider de Ambiente (W2.1) | O bus existe e fica salvo, mas o slider só aparece quando houver som de ambiente | Hoje não existe som de ambiente: um slider que não muda nada confunde o jogador |
| O-3 | antes | Layout do volume (W2.1) | Linha "Som" que abre uma subpágina no mesmo painel | Os painéis não comportam mais 2 ou 3 sliders |
| O-4 | antes | Dono do W2.10 | Vitral, e não o Ponte | O W2.10 usa o mesmo painel e o mesmo padrão de subpágina do W2.1. O Ponte está na pausa |
| O-5 | antes | Escopo de vídeo no PC | Modo (janela, sem bordas, exclusiva), resolução, monitor, VSync, limite de FPS, confirmação com reversão em 10 s, Alt+Enter/F11, tudo salvo | Boas práticas pedidas pelo usuário |
| O-6 | antes | Botões do menu em retrato | Também passam a seguir o print (~0,63 da largura de pedra), além do logo | O usuário pediu "conforme o print"; a Lupa mediu a diferença |
| O-7 | agora | Medalha (recompensa 3★) | Uma medalha por Level (máximo 15), arte final com as 15 | Evita farm. CONFIRMADO pelo usuário em 09/12: cada Level com 3★ dá 1 medalha, e com 15 a carta final com todos os heróis é liberada. Pode mudar quando entrarem os Levels 16-30 |
| O-8 | agora | Baseline de memória em paisagem | Não medir | Exigiria trocar a orientação salva do jogador no aparelho. O retrato é o pior caso |
| O-9 | agora | Meta do W3.1 | Pior caso Graphics ≤ 120 MB e PSS ≤ 300 MB, heróis lossless | Proposta da Forja. É cerca de 30% abaixo do baseline |
| O-10 | agora | Retenção de memória entre telas | Investigar depois do W3.1 (menu 238 → 370 MB depois de uma fase) | A compressão não resolve memória que fica presa |
| O-12 | agora | Isolar o W3.1 (compressão) | Num worktree próprio (`E:\Cartitas_w31`) até a revisão visual, e entrar no tronco num commit separado | A reimportação mudaria as capturas de antes/depois dos outros papéis no meio da revisão |
| O-13 | agora | Mudo na subpágina Som | As 3 trilhas ficam com a mesma largura e centralizadas, e o mudo vai para uma linha própria junto do Restaurar padrão | Só a linha Geral tinha o botão de nota, o que deixava um slot vazio nas outras e encostava no ornamento |
| O-14 | agora | Botão Mudo | Só o ícone (nota normal ou cortada), com tooltip no PC, nas duas orientações | O texto "Mudo" e "Restaurar padrão" em PT não cabia nos miolos da linha |
| O-11 | agora | `.gitignore` | Adicionar `*.jks` e `*.keystore` | Proteção contra commitar a chave de release |

| O-15 | agora | Linha Vibração (W2.9) | Fica com a Vitral (UI); a Trinca entrega a API no Game | A Vitral já está mexendo nos mesmos trechos das Configurações por causa do Vídeo |
| O-16 | agora | APK do W3.1 maior (162 → 222 MB) | A Forja tenta ETC2 nos fundos opacos, tira mipmaps onde não precisa e aplica size_limit pela regra 4x antes de aprovar | Memória era o objetivo, mas o APK não pode crescer 37% |

| O-17 | agora | Estado "Manter estas configurações?" | Só os botões Manter/Reverter, sem o check/X do painel; Esc/voltar reverte; texto "Revertendo em N s" | Dois pares de confirmação na tela eram ambíguos |

| O-18 | agora | Redistribuição | O Ponte (livre após a pausa) assume W2.8, W4.6, W3.7, o bug do main_menu e W2.5; a Vitral fica com W2.2, W2.4 e W2.7 | Equilibrar a carga, porque a Vitral acumulava 8 itens. O Ponte já conhece o mapa e o fluxo do menu |
| O-19 | agora | Navegação "voltar" | Cada tela trata o próprio voltar com a mesma regra, sem o helper central BackNav da spec | Funciona e está testado (smoke_back_nav). O helper pode vir depois |

| O-20 | agora | Retenção de memória entre telas | A Forja implementa `UiHelpers.clear_screen_caches()`, chamada num helper único de troca de cena | A causa foram caches estáticos de textura (menu 56 → 219 MB depois de uma fase; com a limpeza cai para 61 MB) |
| O-21 | agora | APK do W3.1 | 194,5 MB na rodada 2 (antes 162 MB, rodada 1 222 MB) | Textura VRAM não comprime no zip. A troca vale pela memória no aparelho, mas a decisão final espera a medição no Note9 |

| O-22 | agora | Ícone da aba da Reserva | Trocar o StyleBoxFlat pelo verso de carta do pack em miniatura. Só vira pedido de asset se nada servir | Regra da §3: nada de placeholder visual |

| O-23 | agora | Progresso da fase no HUD (W2.7) | Texto curto "Restam 27 · 5 livres" no lugar dos ícones | Os ícones ficaram ilegíveis no tamanho do HUD |
| O-24 | agora | Troca de modelo | Todos os agentes, menos o orquestrador, vão para o Sonnet 5.5 ao fim da fatia, com handoff em `docs/handoff/` | Pedido do usuário |

| O-25 | agora | Balão do tutorial | Nunca cobre carta alvo do passo atual nem do seguinte (faixa livre calculada pelas cartas alvo). Véu com borda suave e anel pulsando. A linha "Restam/livres" fica escondida no tutorial | Regra da spec ("fora do alvo"). Um jogador novo não pode perder o alvo de vista |

| O-26 | agora | Meta de memória | A meta principal é Graphics ≤ 120 MB no pior caso. A de PSS ≤ 300 é reavaliada depois da medição W3.1 + limpeza juntos, porque o "Code" subiu de 41 para 66 MB com o APK maior (páginas mapeadas do APK) | O PSS mistura páginas do APK que o sistema recupera. O que pesa na GPU é o Graphics |

| O-27 | agora | Cartas das fases 2 e 4 em 360x640 | Aceitar 59,2 px em vez de 60 px (teste ajustado com comentário) | Efeito do rodapé aprovado no W2.4, menos de 1,5% do tamanho da carta |
| O-28 | agora | Inclinação ausente no Note9 | Bug: a sonda do giroscópio expira em 0,5 s na abertura do app. A Vitral corrige `device_tilt.gd` na retomada (janela de ~3 s em tempo real e nova tentativa ao voltar ao app) | O Note9 tem giroscópio |

| O-29 | pausa | Terceiro commit | Segurar até a bateria fechar verde | Bateria do tronco em pausa: 46/49. `smoke_music_rotation` oscila (passa isolado). Duas falhas são reais e vão para a retomada: `smoke_endless` (o mapa não carrega ao sair do Infinito: Ponte, com a Forja por causa do `_change_scene`) e `smoke_rapid_taps` (encaixes vazios da Zona do W2.4 contados como slots: Vitral) |

| O-30 | retomada | Dono do W3.6 (fallback do gerador) | Passa da Trinca para o Ponte | O Ponte fechou a fila dele (smoke_endless, auto-pausa no código, capturas de antes); a Trinca segue com W4.2–W4.5 |
| O-31 | retomada | Meta de memória do W3.1 | Aprovar o W3.1 com 125,6 MB de Graphics no pior caso (meta era 120). Os ~6 MB restantes viram item de baixa prioridade (cache da Coleção e do fundo do menu), sem tocar nos lossless da D1 | Queda de 28% no Graphics e 89 MB no PSS frente ao baseline. Faltam menos de 5% para a meta |
| O-32 | retomada | W3.8: build de 32 bits | Não incluir armeabi-v7a | Somaria de 76 a 83 MB no APK universal. Só faria sentido com AAB dividido, se o alcance justificar (docs/qa/armeabi-v7a-evaluation-2026-12.md) |
| O-33 | retomada | Dica de cadeado no mapa (W2.8) | Quando não houver espaço livre junto do nó, a dica vai para uma posição fixa na borda inferior da área segura do mapa, com a mesma arte de placa | Na segunda rodada, a dica flutuante ainda cobria o próprio cadeado ou a placa do Infinito. Na posição fixa nunca cobre |
| O-34 | retomada | Os ~6 MB restantes | Cartões bloqueados da Coleção e da revelação passam a usar uma silhueta gerada da própria arte (só alfa, ~384 px), em vez do retrato lossless escurecido. A Forja faz o script em tools/, a Vitral faz a troca na tela, e o visual tem de ficar idêntico | Cada herói bloqueado carregava ~5,5 MB para mostrar uma sombra preta. A economia estimada é de 35 a 45 MB, sem tocar na arte desbloqueada (D1) |
| O-35 | retomada | Dono do W4.4 (combos) | Passa para o Ponte, se a Trinca ainda não tiver começado. A Trinca fica com o W4.3 e o W4.5 | O Ponte fechou o W3.6. Assim a Wave 4 corre em paralelo, seguindo a spec dela |
| O-36 | final | Erro "blit_rect in compressed image" depois do W3.1 | A Forja corrige o `UiHelpers._editable_image`: quando a textura é um AtlasTexture, descomprime o atlas antes de recortar | Era só a sombra da seta Voltar no HUD do Level que tinha sumido. Voltar o ícone para lossless custaria ~5 MB de VRAM, e a correção no helper protege atlases futuros |
| O-37 | 09/12 | Silhuetas no aparelho | Manter | O A/B no Note9 não mostrou ganho mensurável (no PC foram -54 MB). O visual é idêntico, então a troca é inofensiva |
| O-38 | 09/12 | A Onda 4 subiu a memória (Level 9 com 161-165 MB de Graphics, Coleção com 143-145) | A Forja reduz os assets novos de UI (balão 6 MB, rabicho 4,2 MB, placa de combo 2,2 MB e os de 1 MB) com size_limit pela regra 4x e/ou VRAM, sem tocar nos lossless da D1. A métrica passa a ser o Gfx dev, que é estável | Os assets novos entraram lossless e em tamanho cheio. O Graphics varia de 85 a 102 MB entre sessões por causa do EGL |
| O-39 | 09/12 | smoke_music_rotation falhava até isolado; probe_generation 1-2% acima do orçamento | Música: teste frágil (a espera usava o tempo dos frames, e a posição vem do relógio de áudio). A Vitral passou a esperar a posição avançar, e o orquestrador acrescentou a checagem de que a faixa não reinicia, para o teste não ficar mais frouxo. Geração: commit sem mexer no orçamento de 4000 ms | Áudio e geração estão idênticos aos commits em que passavam. Isolada, a geração deu 3857-4038 ms com a CPU carregada (~76%). A mudança só toca em UI |
| O-40 | 09/12 | Balão sem rabicho no canto sup. esq. (pedido do usuário): em 16:9 (1280x720) a fala sai do canto em 5-6 de 9 passos do tutorial | Aceito. No Note9 (2,05:1) fica sempre no canto (0/9). Em 16:9 o canto é estreito e a placa vai para a barra da Zona ou para a base do tabuleiro, sem nunca cobrir carta nem cortar texto | O alvo é o celular. Para fixar o canto também em 16:9 seria preciso cobrir a moldura do tabuleiro ou reduzir a fonte abaixo do mínimo. Fica a critério do usuário |
| O-41 | 09/12 | SIGSEGV nativo no smoke_back_nav sob carga (ESC no mapa → troca de cena) | Tentativa de blindagem: call_deferred no ESC deu 7-9/12 crashes, e await process_frame em _change_scene deu 3/12, contra 4-6/12 sem mudança. Nenhuma resolveu, então as duas foram revertidas. A bateria passa a repetir uma vez só o smoke_back_nav quando sai com exit 139 sem erro de script (CRASH_RETRY em tools/run_battery.sh, avisado como RETRY). O teste continua usando o evento de teclado | Crash nativo do Godot 4.7, específico do smoke_back_nav (muitas trocas de cena e rebuilds do menu). Outros smokes de navegação com 12 em paralelo: 0 crashes. Não há causa no nosso código. Reavaliar quando houver patch do Godot. Para o jogador não foi reproduzido (só aparece com carga extrema no PC). **REVISTO (Ponte): era bug do TESTE.** O teste chamava `map2.get_instance_id()` numa cena já liberada, o que é comportamento indefinido e dá SIGSEGV nativo. Prova: repro mínimo sem teclado com 7/8 crashes, contra 0/8 sem a chamada. Correção: os ids passam a ser lidos antes da ação que libera a cena. Resultado: 12/12 OK isolado. Retry removido da bateria. O jogo e o Godot não tinham defeito |

## Testes no aparelho para quando o Note9 voltar
O usuário saiu com o celular. Daqui até o fim, só testes no PC.
- Forja:
  - Medir a memória com e sem as silhuetas (O-34). Os dois APKs saem do mesmo tronco, com 2 aberturas cada. A primeira medição deu inconclusiva: o tronco mudou entre os APKs e o EGL varia de 84 a 100 MB.
  - Entender os +52 MB de Native Heap no Level do APK novo.
  - Arrumar o aparelho: devolver a orientação para paisagem (ficou em retrato) e desligar o `svc power stayon` (ficou ligado).
- Lupa:
  - cintilação do W3.1 em movimento;
  - fim de fase;
  - carta de herói;
  - vibração na trinca;
  - tutorial e itens W4.x no aparelho.
  - W4.4 (combos):
    - sentir a janela de 7 s (ajustável entre 6 e 8 s), a vibração e o pitch;
    - conferir se a lasca do balão some em 740x360 no x5;
    - conferir o contraste do rótulo sobre a explosão em retrato.

## Fechamento no PC (08/12)
Commits na branch `feat/qa-report-cycle`, sem push:
- `373ec49`: W3.1
- `59f273e`: Waves 1 a 4, checkpoint
- `a6c2aa0`: W4.3/W4.4/W4.5, W3.6 e O-36

Bateria: 53/54. A falha é o `smoke_music_rotation`, que oscila só sob carga (passa isolado em todas as reexecuções). Fica pendente endurecer o tempo desse teste.

## Pendências para o usuário
- **Pedido de asset:** placa de título da pausa **sem a engrenagem desenhada** (o `settings_header.png` tem a engrenagem).
- **Testar o Vídeo com dois monitores** no PC (não dá para testar aqui).
- **Destravar o Note9** (travou de novo com PIN): estão esperando a medição do W3.1 e o teste da pausa no aparelho.
- Gerar a keystore de release (W3.4): o roteiro está em `docs/android-release-signing.md`.
- Rabicho do balão com borda dourada (pedido de asset).

## W3.4 concluído (09/12)
- O usuário gerou a keystore de release fora do repositório (`%USERPROFILE%\keys\clawandcrown-release.jks`, alias `clawandcrown`). A senha ficou só com ele.
- `tools/export_android_release.sh` gerou `build/android/ClawAndCrown-release.apk` (192 MB). O `apksigner` verificou com v2=true e v3=true; SHA-256 do certificado `8dd9f9fa2cf84514485469d0b163ef7bcde8c54f646fd5b454caf5a944c57c39`. Critério de aceite do W3.4 atendido.
- Atenção para a publicação: o Google Play exige AAB em apps novos, e o APK universal de 192 MB está perto do limite de 200 MB do módulo base. Avaliar AAB e asset packs antes de enviar (fora deste ciclo).

## Tratamento 2x das artes (09/12, opção 2 do usuário)
| # | Decisão | Por quê |
|---|---|---|
| O-42 | Os PNGs-fonte dos personagens (cartas, heróis, expressões) passam a 2x pelo RealESRGAN anime 6B, com alfa preservado (alpha bleed antes do modelo e alfa passado pelo modelo). Os fundos RGB passam pelo 4x-UltraSharp (o anime 6B apagava a textura pintada). O bunny_rig fica fora | Piloto aprovado pelo usuário (gata) |
| O-43 | O runtime é limitado pelo tamanho exibido (regra 4x do Note9): cartas de tabuleiro 384, heróis 1024, expressões 1024, fundos de paisagem, menu e loading 2560, retrato sem limite, card_bg 1280 | Assim o APK e a memória não crescem. As cartas de tabuleiro caem de 957 para 384 (economia de ~25 MB no Level) |
| O-44 | EXPRESSION_BOUNDS sai de pixels e passa a frações medidas do alfa (data/expression_bounds.json). A Forja faz e avisa a Trinca | Os bounds em pixels quebrariam com o novo tamanho importado |
| O-45 | Sem LFS. Os PNGs passam por compressão sem perda | O histórico já tem 4,8 GB. LFS traria cota e complexidade |
| O-46 | Escolha do usuário (10/12): as 52 expressões que estavam lossless (mode 0) passam para WebP lossy q0,85 (mode 1), como os retratos base dos heróis. Revisa a D1 só para as expressões | Com as artes 2x, o APK release foi para 220 MB, acima do limite de 200 MB do Google Play. A estimativa é de 180-185 MB. A Lupa compara lado a lado antes do commit |
