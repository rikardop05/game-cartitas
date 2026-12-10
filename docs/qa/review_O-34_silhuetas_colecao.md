# Revisao Lupa — O-34 silhuetas dos cartoes bloqueados da Colecao (Forja) — 08/12
Capturas: docs/visual-reference/silhouettes/ (before/after, PT/EN, 360x640 e 640x360, 1x).
## Veredito: APROVADO
- Diff medido por mim (abaixo do cabecalho, 20% superior excluido): media 0,23–0,27/255, maximo 30–32/255; so 0,63–0,66% dos pixels >8 e 0,012–0,015% >24, concentrados nas bordas das silhuetas. Mascara de forma (luminancia >60) difere 0,44% da uniao: contorno igual.
- Posicao/escala: teste de deslocamento ±1 px nao melhora o diff (melhor deslocamento = 0,0): cada cartao bloqueado esta no mesmo lugar e tamanho (as 7 silhuetas conferidas na comparacao 3x e no diff nos 4 layouts).
- Visual (3x): mesma cor e mesmo contorno; a nova e um pouco mais nitida por dentro (menos borrao de mipmap), sem artefato de compressao. Cadeado e moldura inalterados.
- Obs.: "top" e "end" sao capturas identicas (a grade de 15 cartoes cabe sem rolar), entao nao ha mais cartoes a conferir.
