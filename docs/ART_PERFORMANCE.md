# Desempenho da paisagem v4

Medição de 01/12/2026 na Intel UHD deste computador, Godot 4.7.2 Standard, OpenGL 3.3, Compatibility, perfil Leve a 1280 × 720. A referência foi o commit `d40595c`. As duas execuções usaram a seed 28491, as mesmas câmeras e uma travessia de 128 m em 15 s. As vistas estáticas duraram quatro segundos.

| Vista | FPS médio antes → depois | Frame médio antes → depois | p95 antes → depois | p99 antes → depois | Primitivas antes → depois | Draw calls antes → depois |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Floresta baixa | 116,97 → 120,23 | 8,55 → 8,32 ms | 11,23 → 8,73 ms | 13,25 → 9,11 ms | 54.853 → 54.302 | 75,0 → 72,0 |
| Deserto | 119,97 → 120,09 | 8,34 → 8,33 ms | 9,20 → 8,88 ms | 11,58 → 9,26 ms | 33.178 → 33.584 | 56,0 → 53,0 |
| Transição | 119,21 → 119,70 | 8,39 → 8,35 ms | 10,00 → 8,90 ms | 13,82 → 11,01 ms | 35.794 → 35.136 | 62,0 → 61,0 |
| Travessia | 118,32 → 120,07 | 8,45 → 8,33 ms | 11,63 → 8,86 ms | 14,26 → 9,30 ms | 38.859 → 39.026 | 67,4 → 66,5 |

Todos os cenários mediram aproximadamente 120 FPS nesta rodada, com a sincronização padrão do jogo. Na travessia, houve colisão disponível nas 76 amostras das duas versões. O maior frame da travessia foi 19,75 → 13,70 ms. O maior tick registrado de streaming foi 12,01 → 13,15 ms e a maior fatia de construção de chunk foi 3,88 → 2,62 ms. O pico residente foi 277,7 MiB na referência e 301,3 MiB na nova execução, que também incluiu as camadas isoladas e capturas.

## Material, névoa e luz

`Medir.ps1 -Arte` mede quatro estados com VSync desativado e a câmera fixa. Cada passagem dura três segundos. Desligar o grão preserva a paleta por vértice. Desligar o sol preserva a luz ambiente.

| Bioma | Estado | FPS médio | Frame médio | p99 |
| --- | --- | ---: | ---: | ---: |
| Floresta baixa | Completo | 558,77 | 1,79 ms | 3,84 ms |
| Floresta baixa | Sem grão | 449,22 | 2,23 ms | 5,18 ms |
| Floresta baixa | Sem névoa | 532,28 | 1,88 ms | 4,33 ms |
| Floresta baixa | Sem sol | 607,28 | 1,65 ms | 3,76 ms |
| Deserto | Completo | 581,72 | 1,72 ms | 4,40 ms |
| Deserto | Sem grão | 471,91 | 2,12 ms | 6,23 ms |
| Deserto | Sem névoa | 552,09 | 1,81 ms | 4,02 ms |
| Deserto | Sem sol | 548,69 | 1,82 ms | 4,24 ms |

Estas passagens registram o tempo de frame do aplicativo inteiro. A ordem por tempo variou entre os estados e não permite atribuir um custo isolado confiável em milissegundos a cada camada. Os draw calls permaneceram em 72 na floresta e 53 no deserto em todos os estados. A cena completa permaneceu dentro da meta nos trechos medidos.

Ver [decisões artísticas](ART_DIRECTION.md) e [instruções de execução](../README.md).
