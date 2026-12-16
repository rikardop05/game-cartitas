# Engasgo do mascote na volta ao humor IDLE

Medição no PC (Windows, RTX 5070), janela real de 1920x1080, nível 8, heroína bunny.
Sonda: `tests/probe_mascot_mood.gd` (carrega o nível, força o humor HAPPY e mede o frame da
transição de volta para IDLE, 8 vezes).

## Antes e depois

| Medida | Antes | Depois |
|---|---:|---:|
| Pior frame na transição para IDLE | 66,5 ms | 1,7 ms |
| Frames das 8 transições | 64, 64, 66, 64, 65, 64, 64, 64 ms | 1, 1, 1, 1, 1, 1, 1, 1 ms |
| Linhas de aviso Bone2D na execução | 140 (14 avisos por transição, com backtrace) | 14 (uma única vez, na carga do nível) |

No Note9 da Forja o mesmo frame aparecia com 160 a 165 ms.

## Causa (3 linhas)

1. Ao sair do IDLE, `_sync_rig()` dava `queue_free()` no rig; ao voltar, fazia `load(RIG_SCENE)` e `instantiate()` dentro do frame do jogo.
2. A montagem do Skeleton2D da instância nova emite 14 avisos `No Bone2D children` com backtrace completo (caro em build debug) e recalcula todos os bones.
3. Tudo isso caía no mesmo frame da troca de humor, daí o pico de 60 a 160 ms.

## Correção

- `scripts/ui/mascot.gd`: a cena do rig é carregada uma vez no `_ready` (e a instância é criada lá para a heroína que usa rig); a instância passa a ser reaproveitada - escondida e com a animação parada quando o humor não é IDLE, e reexibida com a animação reiniciada do tempo 0, que é exatamente o timing de uma instância nova.
- Nada muda de tamanho, posição nem velocidade da animação.

## Equivalência visual

- Capturas `mascot_idle_before.png` / `mascot_idle_after.png` (336x688, mesmo instante da animação, pausada).
- As transformações globais dos bones amostrados são idênticas entre a instância persistente e uma recriada.
- Diferença de pixels entre as duas capturas: 0,3% dos pixels acima de 8/255, máximo 22/255, média 0,045/255 (só bordas com antialiasing).

## Avisos Bone2D restantes

Os 14 avisos ainda saem uma vez, na carga do nível, porque vêm da estrutura do rig (Bone2D folhas sem filhos Bone2D). Eliminá-los exigiria mudar o esqueleto, o que mexeria na pose. O Bone2D do Godot 4.7 não expõe mais o `autocalculate_length_and_angle` do Godot 3 (testado: a propriedade não existe), então não há como desligar o cálculo sem alterar a cena. Eles saíram do caminho de gameplay.

## Testes

- `tests/test_mascot_heroes.gd`: 9/9.
- `tests/test_mascot_lines.gd`: 21/21.
- `tests/smoke_mascot_hints.gd`: OK.
- `tests/smoke_bunny_rig.gd`: OK.
