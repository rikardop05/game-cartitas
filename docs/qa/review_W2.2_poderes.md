# Revisão W2.2 — Poderes com nome e saldo (Vitral) — Lupa, QA — 08/12/2026

Capturas: `docs/visual-reference/w2_2_powers/{before,after}` (24/32): PT/EN, campanha e Infinito, 640x360, 740x360, 360x640 e 360x800, hud e empty_tap.

**Veredito: APROVADO, com 2 nits.**

| Item | Resultado |
|---|---|
| Nome sob o ícone | OK. Segurar/Desfazer/Embaralhar e Hold/Undo/Refresh em creme com contorno, legíveis nas duas orientações. Em paisagem cabem na coluna; em retrato cabem na bandeja de 3 células |
| Ícone encolhido | OK. Em 360x640 a torre passa de ~75 px para ~70 px de altura (arquivo 720x1280), o que não prejudica a leitura. O selo xN fica no ícone, como antes |
| Saldo zero | OK. Ícone, selo e nome acinzentados no Desfazer x0, e dá para distinguir dos outros dois de longe |
| Balão do Ace | OK. Campanha: "Desfazer acabou. Complete níveis..." / "Out of Undo. Clear Levels to earn more!". Infinito: "...A cada 3 rodadas você ganha um poder!". Cabe numa linha em 360x640 (até x≈695 de 720) e em 740x360 |
| Layout geral | OK. Nada se desloca além da bandeja de poderes |

## Nits (não bloqueiam)
1. Retrato 360x640: o "r" final de "Embaralhar" fica a ~6 px (≈3 dp) da moldura laranja da bandeja, e a base do texto fica a ~3 dp da borda inferior. Cabe, mas sem folga. Se der, 1 dp a menos no nome ou na margem interna da célula da direita.
2. O nome desabilitado ("Desfazer" em x0) tem contraste baixo sobre a madeira. Como é de propósito, está aceito; só não escureça mais.

## Pendente
- O limite conhecido (o balão inicial do Ace substitui o aviso no primeiro segundo) está aceito.
- No Note9: conferir o tamanho do nome no aparelho quando a Forja instalar o APK do tronco.
