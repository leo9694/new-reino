# Materiais painterly 1.1

A revisão toma as imagens anexadas como referência para o desenho das formas. A direção de cor e luz do mundo segue a fantasia painterly do projeto. O gerador usa formas matemáticas novas, produzidas inteiramente em memória. [Referência artística do mundo](reference/painterly-fantasy.png)

| Material | Desenho da receita |
| --- | --- |
| Gramado | Pequenos feixes curvos de lâminas sobre áreas verdes e aberturas de pedra |
| Musgo | Manchas macias de verde sobre um leito de pedra biselada |
| Terra | Placas terrosas com trincas finas e variação nas faces |
| Areia | Cristas oblíquas em curvas irregulares, com lado de luz e lado de sombra |
| Rocha | Placas azul-acinzentadas, vales escuros e bordas com luz suave |
| Casca | Placas alongadas com sulcos frios e faces quentes |
| Folhagem | Ramos com folhas pontudas sobrepostas, nervuras e bordas suaves |
| Vegetação seca | Mechas curvas de palha, com pontas mais claras |
| Cactos | Costelas foscas, aréolas alternadas e relevo pontual |

O gerador calcula placas de Voronoi periódicas com bisel e pigmento por célula. Lâminas, galhos e folhas são rasterizados como formas curvas na própria textura, com a mesma cobertura usada na altura. O ruído suave deforma as formas e acrescenta variação de pigmento. Os gradientes do relevo ainda vêm de diferenças centrais entre vizinhos periódicos. Cada receita mantém a edição de seed, escala, tinta, resolução e detalhe na galeria.

Na primeira captura, o campo ficou parecido com calçamento e as rochas grandes herdaram juntas pequenas demais. Na revisão, as juntas ficaram restritas às aberturas do gramado. A textura das rochas grandes usa uma frequência menor, e os detalhes de solo perdem influência mais cedo com a distância. A trama da areia aparece em primeiro plano sem dominar as dunas.

As capturas comparam a seed 28491, mesmas posições, perfil Leve a 720p e sombras híbridas. A geometria, a colisão, os chunks e as posições da vegetação são os mesmos.

| Vista | Versão anterior | Revisão |
| --- | --- | --- |
| Nove amostras | [Antes](screenshots/materiais_amostras.png) | [Depois](screenshots/materiais_1_1_amostras.png) |
| Trilha ao nível do jogador | [Antes](screenshots/materiais_trilha.png) | [Depois](screenshots/materiais_1_1_trilha.png) |
| Floresta | [Antes](screenshots/materiais_depois_floresta.png) | [Depois](screenshots/materiais_1_1_floresta.png) |
| Deserto | [Antes](screenshots/materiais_depois_deserto.png) | [Depois](screenshots/materiais_1_1_deserto.png) |
| Transição | [Antes](screenshots/materiais_depois_transicao.png) | [Depois](screenshots/materiais_1_1_transicao.png) |

Na folha de amostras, a ordem é grama, musgo, terra, areia, rocha, casca, folhagem, vegetação seca e cacto. [Galeria em 2D e 3D](screenshots/materiais_1_1_galeria.png)

## Medição

Godot 4.7.2 Standard em Compatibility, Intel Core i5-1235U e Intel UHD (OpenGL 3.3.0, driver 32.0.101.7088). Medição de 01/12/2026 em 1280 × 720. As duas execuções usaram a mesma seed, pontos de vista, trajeto de 128 m, raio de dois chunks e sombras híbridas. A revisão também gerou capturas.

| Vista | FPS médio antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 115,96 → 102,65 | 8,62 → 9,74 | 9,31 → 15,45 | 16,69 → 18,33 |
| Deserto | 104,73 → 111,52 | 9,55 → 8,97 | 16,88 → 14,48 | 17,59 → 16,73 |
| Transição | 117,70 → 111,68 | 8,50 → 8,95 | 9,47 → 14,34 | 16,39 → 16,40 |
| Travessia | 113,01 → 107,31 | 8,85 → 9,32 | 15,52 → 14,58 | 17,17 → 16,81 |

A geração inicial do banco levou 4,73 → 8,01 s e roda em segundo plano. O pico de RAM residente foi 341,7 → 368,1 MiB. O pior quadro na travessia passou de 26,93 para 22,61 ms. A colisão respondeu a todas as 76 amostras em ambas as travessias. Os resultados variaram com a carga da máquina.

Com VSync desligado e a câmera fixa na transição, a revisão mediu 4,67 ms por quadro com o acabamento legado, 4,85 ms com uma camada dominante, 4,89 ms com mistura, 5,48 ms com mistura e normais, e 4,95 ms com mistura, normais e triplanar. São passagens de três segundos. A variação entre fases limita atribuir as diferenças pequenas a uma técnica isolada.

Para repetir, execute `./Medir.ps1 -Perfil Leve -Materiais -Capturar`.

A suíte `./Testar.ps1 -Grafico` passou sem falhas, incluindo materiais, cinco seeds de terreno, streaming, mapa da galeria e aplicação de prévia. A validação em ambiente carregado passou a usar tempo real e a observar a publicação dos chunks. A execução completa levou 71,69 s nessa rodada.
