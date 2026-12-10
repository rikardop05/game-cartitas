# Revisão das artes 2x (mascote/expressões, cartas 384, Colecao, menu, loading, tutorial)

Entrega: Forja, `docs/visual-reference/w2x_upscale/compare_*.png` (esquerda = antes, direita = depois). HEAD edf90c6 + artes 2x.
Método: separei as duas metades de cada captura, medi caixa do personagem por célula (heroes), variância do Laplaciano (nitidez) por região fixa e diferença antes x depois; ampliei os recortes (NEAREST 2–3x). Recortes em `docs/qa/w2x_cell_h1_r4c1.png`, `w2x_mascot_portL9.png`, `w2x_mascot_landL9.png`.

## Veredito PC: APROVADO, com 2 nits e 1 reparo de método

### 1. Posicionamento do mascote / expressões (heroes_1, heroes_2)
- 28 células por folha (7 colunas x 4 linhas), 2 folhas = 56 sprites. Centro horizontal, base (pés) e altura: desvio máximo 1 px (heroes_2) e 2,5 px (heroes_1) na escala da folha (célula ~61x83 px, 1 px ≈ 1,6% da célula). O pior caso (heroes_1, linha 4, coluna 1, coelha com braço estendido) tem a mesma pose; a largura +5 px vem do braço/gota de suor, a base e o centro não mudam.
- Linhas/colunas das duas folhas coincidem (faixas 3–86, 88–171, 173–256, 258–341 em ambas). Nada saiu do enquadramento nem mudou de lado. Expressões e emotes (?, !, raiva) nas mesmas células.
- Limite: as folhas têm só ~430 px de largura por metade, então não dá para medir nitidez nelas; use as capturas de jogo abaixo.

### 2. Mascote em jogo (L9 paisagem 640x360 e retrato 16:9; tutorial)
- Posição idêntica (mão, espada, gola e rodapé do mascote nos mesmos pixels).
- Nitidez medida: tutorial 1,03–1,05 (paisagem/retrato) = igual ou melhor. L9: contornos preservados; a textura granulada do braço escuro e o pelo ficaram mais lisos (queda do Laplaciano 0,76 em paisagem e 0,32 em retrato no recorte, principalmente pelo grão/ruído removido; contorno e brilho do metal seguem nítidos). **Nit 1**: se a Forja/Vitral quiser manter o grão original do traje escuro, é a única diferença visível; não há borrão nem halo.

### 3. Cartas do tabuleiro (384) — L9 paisagem e retrato 16:9/20,9:9
- Os decks (cartas fixas no canto, mesmo lugar): nitidez 1,10–1,18x melhor depois (paisagem e retrato).
- O tabuleiro tem outro embaralhamento entre antes e depois, então a métrica global não compara (retrato 0,90/0,94, paisagem 1,05 refletem só a posição das cartas). Em ampliação as molduras e a arte das cartas estão limpas; sem artefatos/escada/halo.
- Poderes (Segurar/Desfazer/Embaralhar) e Zona: razão 1,000 (inalterados).

### 4. Colecao (grade e detalhe, paisagem e retrato)
- Enquadramento da carta de Mira idêntico; fundo/moldura iguais; texto do painel inalterado. Nitidez: detalhe paisagem 1,06 (esquerda, a carta, 1,17; direita, painel, 1,000), detalhe retrato 0,99–1,00, grade retrato 1,02–1,06. Sem artefato.

### 5. Menu / loading / tutorial
- Menu paisagem: igual, mais nítido (1,67x no fundo, que o upscale refina); botões/logo inalterados. Menu retrato: 1,23x; 32% dos pixels mudam por o fundo balançar (esperado, ver handoff).
- Tutorial L1 (instrução paisagem, dica retrato): mascote e placa iguais, nitidez 1,06 / 1,00.
- **Reparo de método (loading, `compare_loading_*`)**: antes e depois mostram splash DIFERENTES (aleatório): antes = elenco no cenário roxo, depois = lobo com caneca/rato; 82% dos pixels mudam. Não dá para julgar a arte do loading com este par. Peça à Forja recapturar com a mesma imagem (fixar a semente do splash ou escolher a mesma) se o loading faz parte da entrega. O texto "Carregando..." e a mascote chibi estão no mesmo lugar nos dois.

## Pendente (aparelho)
- O APK 2x está no Note9 (save intacto), mas o usuário está no WhatsApp; confirmei só o app em primeiro plano (dumpsys, sem captura). Serial do adb: 26c2b6d03a217ece.
- Quando liberar: conferir no aparelho mascote/expressões em jogo, cartas do tabuleiro (L9 ou o que houver) e Colecao (grade e detalhe, paisagem/retrato), olhar principalmente nitidez/mosaico em 4 px/dp e uso de memória.
