# Acabamento painterly

A revisão usa a [referência de fantasia painterly](reference/painterly-fantasy.png) e parte do commit `9c7a062`. As capturas usam a seed 28491 e os mesmos locais do comparativo da paisagem v5.

## Revisão visual

- As cinco árvores reutilizáveis ganharam troncos mais graduais, forquilhas mais espessas e copas com assimetria por altura e direção. O LOD próximo tem contornos mais redondos e continua limitado pelo teste de faces. De longe, os galhos e volume principal ainda descrevem a silhueta. [Geometria vegetal](../procedural/geometry/vegetation_models.gd)
- A folhagem, a casca, a pedra e as pétalas usam gradientes por vértice. As copas recebem verdes mais frios por baixo e leves manchas douradas nas faces altas. Os objetos sólidos compartilham um material que dispensa a amostra de textura. A luz ambiente foi ajustada para preservar os galhos na sombra. [Shader painterly](../rendering/painterly.gdshaderinc)
- O solo mistura manchas em coordenadas globais, terra mais úmida nos pontos escuros e tons de líquen nos afloramentos. Uma textura procedural de um canal, 128 × 128 com mipmaps, reúne pinceladas baixas e pigmento fino. O solo usa uma amostra por fragmento de perto, com redução a partir de 25 m de profundidade de câmera. Ultra Leve mantém a cor por vértice. [Paleta](../rendering/world_palette.gd) · [Textura procedural](../rendering/ground_material.gd)
- Pedras reaproveitam lajes assimétricas, com base tingida pelo solo e arestas mais iluminadas. Pedras pequenas se concentram nas regiões expostas. Os tufos mais arqueados e as flores com pétalas em duas tonalidades ficam em manchas e bordas de clareira. A distribuição de elementos baixos passou para a versão 6. Os fluxos das árvores, cactos e grandes marcos mantêm os pontos de origem da v5. [Rochas](../procedural/geometry/rock_models.gd) · [Distribuição](../procedural/biomes/scatter.gd)

A primeira rodada visual mostrou copas ainda angulosas de perto e um chão suave demais após reduzir as listras. O refinamento aumentou a resolução dos contornos no LOD próximo e recuperou a textura fina do solo.

## Capturas

| Vista | Paisagem v5 | Acabamento |
| --- | --- | --- |
| Floresta | [Antes](screenshots/paisagem_depois_floresta.png) | [Depois](screenshots/acabamento_floresta.png) |
| Árvores de perto | [Antes](screenshots/paisagem_detalhe_floresta.png) | [Depois](screenshots/acabamento_detalhe_floresta.png) |
| Deserto | [Antes](screenshots/paisagem_depois_deserto.png) | [Depois](screenshots/acabamento_deserto.png) |
| Cacto e areia de perto | [Antes](screenshots/paisagem_detalhe_deserto.png) | [Depois](screenshots/acabamento_detalhe_deserto.png) |
| Transição | [Antes](screenshots/paisagem_depois_transicao.png) | [Depois](screenshots/acabamento_transicao.png) |
| Trilha | [Antes](screenshots/paisagem_trilha_floresta.png) | [Depois](screenshots/acabamento_trilha.png) |

[Galeria dos dois biomas em cinco seeds](screenshots/acabamento_seeds.png)

## Desempenho antes e depois

Medição de 01/12/2026 em Windows 11, Intel Core i5-1235U, Intel UHD com OpenGL 3.3.0 (32.0.101.7088) e Godot 4.7.2 Standard em Compatibility. Perfil Leve e viewport de 1280 × 720, sombras híbridas, seed 28491, mesmo enquadramento, quatro segundos por vista e travessia de 128 m em quinze segundos.

| Cena | FPS médio | Quadro médio (ms) | p95 (ms) | p99 (ms) | Chamadas de desenho | Primitivas |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Floresta | 118,94 → 116,46 | 8,41 → 8,59 | 11,79 → 12,78 | 13,59 → 15,21 | 96,0 → 94,0 | 72.828 → 72.251 |
| Deserto | 115,47 → 118,71 | 8,66 → 8,42 | 12,00 → 9,48 | 16,83 → 13,69 | 77,0 → 75,0 | 46.314 → 44.944 |
| Transição | 119,03 → 114,20 | 8,40 → 8,76 | 11,16 → 13,92 | 12,33 → 16,19 | 87,0 → 88,0 | 51.512 → 50.750 |
| Travessia | 119,15 → 118,21 | 8,39 → 8,46 | 10,71 → 10,43 | 12,40 → 14,53 | 87,8 → 86,1 | 56.553 → 55.807 |

As duas travessias tiveram apoio do terreno nas 76 amostras de colisão. O pico de RAM residente foi de 305,4 → 306,0 MiB. A construção média de chunk foi de 85,59 → 78,76 ms e a maior fatia, de 3,28 → 2,88 ms na rodada. Na execução adicional com capturas, a travessia marcou 120,01 FPS, 8,33 ms de quadro médio e p99 de 12,17 ms. Os percentis variaram entre rodadas.

### Custo da vegetação

Tempo de quadro médio em milissegundos em vistas fixas, com VSync desativado. O modo de vegetação principal mostra árvores na floresta e cactos no deserto.

| Cena | Completo | Somente vegetação principal | Sem vegetação |
| --- | ---: | ---: | ---: |
| Floresta | 2,86 → 2,95 | 2,48 → 2,49 | 2,05 → 2,59 |
| Deserto | 2,35 → 2,68 | 2,21 → 2,73 | 2,14 → 2,53 |

Na floresta, ativar as árvores acrescentou 26 chamadas de desenho nas duas versões. As primitivas adicionais passaram de 18.142 para 20.006, refletindo os contornos mais redondos das copas. Ativar arbustos, tufos e flores manteve 16 chamadas e reduziu as primitivas adicionais de 12.238 para 11.589. No deserto, o custo geométrico da vegetação baixa passou de 11 para 9 chamadas e de 1.557 para 1.105 primitivas. As primitivas incluem os passes do renderizador. Diferenças pequenas de tempo entre os modos variaram com a execução e podem mudar de sinal.

### Custo dos materiais

Comparação em câmera fixa e sem VSync. Dentro de cada versão, a troca de acabamento manteve a geometria da cena. A última coluna mostra o tempo de GPU observado no viewport em modo Painterly.

| Cena | Original, quadro (ms) | Painterly, quadro (ms) | Painterly, GPU (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 3,07 → 3,11 | 2,71 → 3,04 | 1,485 → 2,021 |
| Deserto | 2,28 → 3,35 | 2,66 → 3,36 | 1,528 → 1,895 |
| Transição | 2,80 → 2,86 | 3,27 → 2,80 | 1,452 → 1,523 |

O tempo de GPU observado no modo Painterly subiu na floresta e no deserto. O tempo de quadro do material original também subiu nessas vistas. As janelas curtas permitem comparar o resultado medido e têm variação de carga entre passagens. O teste em VSync manteve a travessia em cerca de 118 FPS na mesma máquina.

`./Testar.ps1 -Grafico` passou com zero falhas em 34,30 s, incluindo cinco seeds, costuras de terreno e pigmento, orçamento de malhas, colisão, streaming e laboratório em janela. Para repetir as medições, execute `./Medir.ps1 -Perfil Leve -Vegetacao -Pintura`.
