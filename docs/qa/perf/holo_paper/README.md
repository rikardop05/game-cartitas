# Comparação do foil apenas no papel

Em cada imagem, o holo desligado fica à esquerda e o foil restrito ao papel fica à direita. As seis cartas estão recortadas em escala 2x. O tempo e a fase de sway são iguais nos dois lados.

| TIME | Intensidade 0,75 | Intensidade 1,00 | Intensidade 1,25 |
|---|---|---|---|
| 0 s | [A/B 2x](time_00s_strength_0.75_ab_2x.png) | [A/B 2x](time_00s_strength_1.00_ab_2x.png) | [A/B 2x](time_00s_strength_1.25_ab_2x.png) |
| 2 s | [A/B 2x](time_02s_strength_0.75_ab_2x.png) | [A/B 2x](time_02s_strength_1.00_ab_2x.png) | [A/B 2x](time_02s_strength_1.25_ab_2x.png) |
| 4 s | [A/B 2x](time_04s_strength_0.75_ab_2x.png) | [A/B 2x](time_04s_strength_1.00_ab_2x.png) | [A/B 2x](time_04s_strength_1.25_ab_2x.png) |

## Medição

| Região | Diff máximo entre desligado e ligado |
|---|---:|
| Moldura | 0,4338% |
| Personagem | 0,4311% |
| Papel | 4,5145% a 9,8094% |

Todas as combinações de tempo, intensidade e carta passaram os limites de 0,5% para moldura/personagem. O papel mostra foil em todas as combinações. Os valores por carta estão em [diff_by_region.csv](diff_by_region.csv); o [resumo da captura](summary.txt) descreve a configuração.

A intensidade de produção está em 1,00. As imagens 0,75 e 1,25 mostram alternativas mais suave e mais forte.
