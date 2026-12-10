# Revisão W2.10 — Opções de vídeo, PC (Vitral) — Lupa, QA — 08/12/2026

Capturas: `docs/visual-reference/w2_10_display/after/` (56: PT/EN, 640x360, 1280x720, 1920x1080 e 360x640, menu e Level, nas páginas principal, Vídeo e Manter, mais o modo Sem bordas).

**Veredito: APROVADO, com 3 nits e 2 conferências pendentes.**

| Item | Resultado |
|---|---|
| Página principal em paisagem | OK. "Som" e "Vídeo" dividem a linha, com duas placas do pack, e "Apagar progresso" volta a ter linha própria acima do check. No Level, "Sound \| Display" fica abaixo da Ajuda e cabe acima do check |
| Página principal em retrato | OK. "Vídeo" ganha linha própria. O painel cresce para cima e o check e a versão ficam no rodapé, sem sobreposição. No Level, com 6 linhas (Idioma, Orientação, Ambiente, Ajuda, Som, Vídeo), tudo cabe em 360x640 |
| Página Vídeo | OK. Modo, Janela, Sincronia vertical e Limite de FPS legíveis em todos os tamanhos. No modo Sem bordas a linha Janela some, como especificado. Em retrato a janela aparece invertida (720x1280) |
| Textos | OK. "Modo: Sem bordas" / "Mode: Borderless" cabem sem reduzir a fonte da página. A decisão de encurtar está correta |
| Estado Manter | OK no essencial: pergunta, contagem e Manter/Reverter legíveis, em PT e EN |
| 1920x1080 | OK. O painel escala proporcionalmente e o texto fica nítido |

## Nits
1. Contagem: "Voltando em 10 s" é ambíguo (voltando para onde?). Sugestão: "Revertendo em 10 s" / "Reverting in 10 s".
2. No estado Manter, o check verde e o X continuam visíveis junto de Manter/Reverter, e não fica claro o que o check faz ali. Sugestão: esconder o check durante a pergunta ou fazer o check valer como Manter. Se o comportamento já for Reverter ao fechar, um X basta.
3. O estado Manter ocupa só a metade de cima do miolo; a de baixo fica vazia. Opcional: centralizar o bloco na vertical.

## Pendente
- Monitor duplo: não testado (1 monitor). Fica para quando houver um segundo monitor.
- Android: conferir no Note9 que a linha Vídeo **não** aparece, junto com o roteiro do W1.1–W1.3, quando o APK do tronco for instalado.

## Reenvio dos nits (after2) — APROVADO
- "Revertendo em 10 s" / "Reverting in 10 s". **OK.**
- No estado Manter, o check e o X somem e ficam só Manter/Reverter. **OK.**
- O bloco Manter fica centralizado na vertical do miolo em 640x360, 1280x720, 1920x1080 e 360x640, no menu e no Level, PT e EN. A pergunta cabe na largura em retrato. **OK.**
