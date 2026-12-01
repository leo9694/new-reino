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

## Prado dourado, pedra azul e pinceladas de terreno

A revisão 2 das receitas usa os prados da referência para orientar os verdes iluminados, as sombras azuladas e as trilhas claras. A floresta alterna prado ao sol, relva em sombra, musgo e terra. O deserto usa areia dourada mais calma e arenito quente. Rochas de floresta têm planos de ardósia azul e faces claras. As cores do céu e das cristas distantes acompanham essa diferença de temperatura.

| Novo material | Aplicação |
| --- | --- |
| Prado dourado | Manchas largas de verde-amarelo e tufos pintados |
| Ardósia azul | Cristas, encostas e rochas maiores da floresta |
| Arenito | Afloramentos e rochas quentes no deserto |
| Trilha de terra clara | Terra compactada, pó e pedrinhas ao longo dos caminhos |
| Pétalas | Marcas suaves sobre as cores das flores e dos chapéus de cogumelo |

As receitas de terra, casca e rocha agora usam planos de pigmento e falhas localizadas. Ondulações da areia escondem-se dentro de manchas minerais mais amplas. O banco gera 16 camadas em memória, com mapas de cor e relevo periódicos e mipmaps. O terreno combina uma mancha de escala maior, contínua entre chunks, com os materiais de perto. As variantes de vegetação e rocha usam fases diferentes da mesma textura compartilhada. A geometria, a hidrologia e a colocação de objetos continuam usando as seeds existentes.

Abra **F3** para ver as receitas e seus mapas. O comparador **F1 → Pintura** continua disponível. A grade de amostras do benchmark mostra as 16 receitas em ordem de galeria, da esquerda para a direita.

- Floresta [antes](screenshots/materiais_pintura_antes_floresta.png) · [depois](screenshots/materiais_pintura_depois_floresta.png)
- Trilha [antes](screenshots/materiais_pintura_antes_trilha.png) · [depois](screenshots/materiais_pintura_depois_trilha.png)
- Deserto [antes](screenshots/materiais_pintura_antes_deserto.png) · [depois](screenshots/materiais_pintura_depois_deserto.png)
- [Amostras anteriores](screenshots/materiais_pintura_antes_amostras.png) · [16 materiais atuais](screenshots/materiais_pintura_depois_amostras.png) · [Galeria F3](screenshots/materiais_pintura_depois_galeria.png)

Comparação em 01/12/2026 com a revisão `78c3041`. As capturas usam a seed 28491 e as mesmas posições de câmera. Execute `./Medir.ps1 -Perfil Leve -Materiais -Capturar`. Hardware Intel UHD, driver OpenGL 3.3 32.0.101.7088, Godot 4.7.2 Standard com Compatibility, perfil Leve a 1280 × 720, raio dois e sombras ativas.

| Cena | FPS médio anterior → atual | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 119,16 → 119,89 | 8,39 → 8,34 | 9,08 → 9,19 | 10,74 → 9,61 |
| Deserto | 120,03 → 119,99 | 8,33 → 8,33 | 8,84 → 8,95 | 9,33 → 9,58 |
| Transição | 120,06 → 119,71 | 8,33 → 8,35 | 8,81 → 9,03 | 9,17 → 9,82 |
| Travessia de 128 m | 118,83 → 119,42 | 8,42 → 8,37 | 8,86 → 9,20 | 13,15 → 10,22 |

O pico residente passou de 415,5 para 424,2 MiB. O preparo assíncrono do banco levou 9,17 s antes e 7,98 s depois. O tempo médio de geração por chunk no roteiro passou de 111,63 para 59,78 ms. As duas medições são amostras individuais e o tempo de geração inclui a espera de publicação no streaming. A travessia manteve colisão nas 76 amostras. A suíte `./Testar.ps1 -Grafico` passou em 48,09 s, incluindo o teste de continuidade RGB das bordas de albedo e relevo das 16 receitas.
