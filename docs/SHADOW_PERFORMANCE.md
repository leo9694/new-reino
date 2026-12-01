# Desempenho das sombras

Medição de 01/12/2026. Intel Core i5-1235U, Intel UHD 32.0.101.7088, Godot 4.7.2 Standard, OpenGL 3.3 Compatibility e 1280 × 720 internos. A referência `cfeddc2` e a versão nova rodaram com áudio Dummy. O comparativo usa a sincronização padrão, a seed 28491, as mesmas câmeras e uma travessia de 128 m. As vistas estáticas duraram quatro segundos e a travessia, quinze.

## Perfil Leve antes e depois

| Cena | FPS médio | Frame médio (ms) | p95 (ms) | p99 (ms) | Draw calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| Floresta baixa | 119,72 → 120,09 | 8,35 → 8,33 | 8,97 → 8,80 | 9,66 → 10,06 | 72,0 → 98,0 |
| Deserto | 116,61 → 120,09 | 8,58 → 8,33 | 10,91 → 8,78 | 15,91 → 9,32 | 53,0 → 72,0 |
| Transição | 120,21 → 120,19 | 8,32 → 8,32 | 8,99 → 8,82 | 11,27 → 9,49 | 61,0 → 80,0 |
| Travessia | 119,22 → 119,87 | 8,39 → 8,34 | 9,03 → 8,81 | 12,37 → 9,28 | 66,4 → 85,5 |

## Travessia com os padrões de cada perfil

| Perfil | FPS médio | p95 | p99 | Maior frame | Maior tick de streaming | Pico de RAM |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Leve | 119,87 | 8,81 ms | 9,28 ms | 14,10 ms | 14,25 ms | 306,9 MiB |
| Ultra Leve | 120,22 | 8,81 ms | 9,15 ms | 10,55 ms | 4,74 ms | 283,1 MiB |
| Equilibrado | 119,61 | 8,77 ms | 10,19 ms | 16,89 ms | 16,83 ms | 337,5 MiB |

A referência Leve atingiu 279,4 MiB de RAM residente e 8,37 ms no maior tick de streaming. O pico da versão nova inclui a etapa extra de comparação de camadas. Todas as 76 consultas a colisão por travessia encontraram terreno.

## Custo por camada sem VSync

Cada célula mostra FPS médio / frame médio em ms. A mesma câmera permanece fixa por 2,25 s em cada estado. O bosque foi escolhido pelo maior número de árvores candidatas entre os nove chunks da vizinhança da floresta. O chunk selecionado foi (-1, 0) (25 árvores candidatas). A coluna dinâmica do Ultra Leve mede o atlas de 512² ligado manualmente. Por padrão, o Ultra Leve usa apenas contato.

| Perfil | Cena | Sem sombras | Contato | Dinâmica | Híbrida |
| --- | --- | ---: | ---: | ---: | ---: |
| Leve | Floresta baixa | 430,21 / 2,32 | 409,34 / 2,44 | 377,95 / 2,65 | 373,39 / 2,68 |
| Leve | Deserto | 495,41 / 2,02 | 512,07 / 1,95 | 431,52 / 2,32 | 408,58 / 2,45 |
| Leve | Bosque denso | 448,23 / 2,23 | 538,09 / 1,86 | 450,49 / 2,22 | 449,83 / 2,22 |
| Ultra Leve | Floresta baixa | 620,81 / 1,61 | 669,26 / 1,49 | 521,74 / 1,92 | 578,79 / 1,73 |
| Ultra Leve | Deserto | 698,08 / 1,43 | 706,38 / 1,42 | 656,53 / 1,52 | 629,98 / 1,59 |
| Ultra Leve | Bosque denso | 653,63 / 1,53 | 662,96 / 1,51 | 446,94 / 2,24 | 538,59 / 1,86 |
| Equilibrado | Floresta baixa | 534,23 / 1,87 | 464,18 / 2,15 | 323,73 / 3,09 | 322,47 / 3,10 |
| Equilibrado | Deserto | 450,44 / 2,22 | 482,88 / 2,07 | 330,38 / 3,03 | 268,01 / 3,73 |
| Equilibrado | Bosque denso | 320,57 / 3,12 | 429,16 / 2,33 | 343,22 / 2,91 | 335,27 / 2,98 |

### Trabalho de renderização no perfil Leve

A ordem é sem sombra / contato / dinâmica / híbrida. Primitivas incluem malhas de cena, HUD e os passes contabilizados pelo renderizador.

| Cena | Draw calls | Primitivas |
| --- | --- | --- |
| Floresta baixa | 72,0 / 77,0 / 93,0 / 98,0 | 54.303 / 56.127 / 75.231 / 77.055 |
| Deserto | 53,0 / 58,0 / 67,0 / 72,0 | 33.585 / 34.603 / 44.367 / 45.385 |
| Bosque denso | 67,0 / 72,0 / 90,0 / 95,0 | 54.018 / 55.854 / 77.299 / 79.135 |

Os tempos incluem CPU, driver e GPU. Passagens curtas podem inverter pequenas diferenças, por isso os deltas não se somam como custos isolados. Os contadores mostram o trabalho extra do mapa dinâmico e dos lotes de contato. A medição cobre a máquina local e exclui de sua RAM a memória gráfica compartilhada.

[Configuração e capturas](SOMBRAS.md)
