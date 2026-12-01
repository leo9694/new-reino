# Campos e terreno painterly

O visual segue a fantasia painterly definida para o projeto. O comparativo usa como base `2ba4267`, a seed 28491, o perfil Leve e a mesma posição e orientação de câmera. A altitude do terreno, a colisão e a geração de árvores e cactos usam os fluxos anteriores. A versão do sub-bosque avançou para 7 para registrar a mudança determinística nos elementos baixos. [Referência visual](reference/painterly-fantasy.png)

## Referências técnicas

- **Foundation** descreve cor e colocação da grama conforme o solo e a inclinação, além de iluminação da folhagem e transição à distância. Adaptamos esses princípios usando o pigmento do terreno no lote de grama, limites de inclinação e redução de geometria por distância. [Notas de Foundation](https://www.nomanssky.com/foundation-update/)
- **NEXT** registra melhorias na mistura de texturas e em transições de terreno e objetos. A adaptação diminui o detalhe e a escala dos tufos em faixas contínuas. [Notas de NEXT](https://www.nomanssky.com/next-update/)
- **Origins** documenta texturas de ruído e a combinação das normais geométricas com as de textura. O motor gera o gradiente de micro-relevo em memória e aplica só a componente da perturbação tangente à superfície, com acabamento fosco. [Notas de Origins](https://www.nomanssky.com/origins-update/)
- **Worlds Part I** descreve a renderização de árvores, rochas e grama na GPU e a renovação do vento. Esta revisão usa o MultiMesh existente e um seno no vertex shader que dobra as pontas e preserva a base. [Notas de Worlds Part I](https://www.nomanssky.com/worlds-part-i-update/)
- A descrição pública da palestra de Innes McKendrick apresenta a sequência de geração contínua, polygonização, texturização e população. A adaptação mantém a separação entre as etapas existentes do motor e a malha de alturas por chunk. [GDC Vault](https://www.gdcvault.com/play/1024265/Continuous_World_Generation_in__No_Man_s_Sky)

## Implementação

- A cor por vértice combina manchas amplas, fBm e deformação das coordenadas em espaço global. Altitude, umidade e inclinação guiam grama, terra, areia e pedra. As costuras usam amostras idênticas nos dois lados do chunk.
- Uma textura RGB8 de 128 × 128 com mipmaps guarda pigmento e dois componentes do gradiente calculado por diferenças centrais. Uma mistura celular de Voronoi acrescenta pequenas irregularidades ao pigmento. O shader usa uma leitura na projeção planar e até três na triplanar, restrita às encostas próximas. A perturbação das normais e o contraste da textura desaparecem juntos à distância. Ultra Leve usa o pigmento por vértice.
- Cada célula de grama aprovada pode preencher vizinhanças dentro do próprio quadrado. Um MultiMesh por variante e chunk reutiliza folhas com alturas, larguras, ângulos e cores diferentes. O acabamento suaviza sua iluminação pela direção vertical e usa uma base mais escura.
- Perto, o tufo contém quatro folhas principais curvas e doze adicionais de um triângulo cada. As adicionais encolhem entre 11 e 24 m. As folhas principais encolhem entre 32 e 49 m. A malha intermediária usa quatro triângulos simples por tufo e as cores do terreno representam o campo à distância. O vento é visual e calculado na GPU.
- Árvores mantêm cinco variantes de tronco e copa com normais suavizadas. Arbustos, cactos, flores e rochas receberam ajustes de contorno ou pigmento. Os sólidos usam acabamento fosco e materiais compartilhados.

## Antes e depois

| Vista | Antes | Depois |
| --- | --- | --- |
| Floresta | [Antes](screenshots/campos_antes_floresta.png) | [Depois](screenshots/campos_depois_floresta.png) |
| Deserto | [Antes](screenshots/campos_antes_deserto.png) | [Depois](screenshots/campos_depois_deserto.png) |
| Transição | [Antes](screenshots/campos_antes_transicao.png) | [Depois](screenshots/campos_depois_transicao.png) |
| Trilha ao nível do jogador | [Antes](screenshots/acabamento_trilha.png) | [Depois](screenshots/campos_trilha.png) |

[Floresta sem vegetação geométrica](screenshots/campos_solo_floresta.png) · [Transição sem vegetação geométrica](screenshots/campos_solo_transicao.png)

A primeira captura em pé mostrou tufos ainda isolados e trechos de encosta com textura esticada. O ajuste seguinte espalhou os tufos dentro de cada célula, tingiu a grama com o pigmento já calculado para o chão e estendeu a faixa angular que recebe triplanar.

## Benchmark

Executado em 01/12/2026 no Intel Core i5-1235U com Intel UHD, OpenGL 3.3.0 (32.0.101.7088) e Godot 4.7.2 Standard em Compatibility. Perfil Leve, 1280 × 720 na janela e no viewport, sombras híbridas e raio de dois chunks. Quatro segundos por vista e uma travessia de 128 m em quinze segundos. As duas versões produziram capturas. A revisão também coletou tempos de GPU do viewport.

| Cena | FPS médio antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) | Primitivas |
| --- | ---: | ---: | ---: | ---: | ---: |
| Floresta | 120,10 → 120,10 | 8,33 → 8,33 | 8,71 → 8,99 | 8,99 → 9,95 | 72.250 → 115.621 |
| Deserto | 120,21 → 120,05 | 8,32 → 8,33 | 8,75 → 8,96 | 9,00 → 9,90 | 44.942 → 53.102 |
| Transição | 118,57 → 118,09 | 8,43 → 8,47 | 10,62 → 9,60 | 14,44 → 15,87 | 50.749 → 60.612 |
| Travessia | 118,83 → 119,29 | 8,42 → 8,38 | 9,21 → 9,05 | 13,18 → 12,36 | 55.757 → 73.251 |

Na travessia, o pior quadro passou de 24,75 para 19,28 ms. Isso ainda inclui uma queda pontual abaixo de 60 FPS. O piso respondeu às 76 consultas de colisão nas duas versões. O pico residente foi de 307,7 → 330,3 MiB, com capturas e verificações adicionais na revisão. O tempo médio de construção de um chunk foi de 68,71 → 46,23 ms, e a maior fatia de 2,74 → 3,61 ms nessa rodada. Os números de primitivas incluem passes do renderizador e HUD.

### Densidade de grama na floresta

Câmera fixa, VSync desligado e três segundos por condição. Os demais elementos conservaram sua densidade.

| Densidade | Tempo médio de quadro (ms) | p99 (ms) | GPU do viewport (ms) | Primitivas |
| --- | ---: | ---: | ---: | ---: |
| 0% | 3,25 | 6,23 | 1,967 | 68.710 |
| 29% | 3,18 | 5,75 | 2,299 | 92.150 |
| 58% (Leve) | 3,16 | 8,24 | 2,547 | 115.622 |
| 100% | 3,62 | 11,59 | 2,983 | 149.586 |

Em 58%, a GPU do viewport mediu 0,58 ms a mais que em 0%. Em 100%, o acréscimo observado foi de 1,02 ms. Foi mantido o ajuste de 58% no Leve para equilibrar preenchimento próximo e custo.

### Material sem vegetação geométrica

Mesma câmera de transição e geometria. VSync desligado, três segundos por condição.

| Modo | Tempo médio de quadro (ms) | GPU do viewport (ms) |
| --- | ---: | ---: |
| Pigmento por vértice | 2,02 | 1,044 |
| Textura planar | 1,69 | 0,907 |
| Planar e normal procedural | 1,84 | 1,000 |
| Normal procedural e triplanar nas encostas | 1,79 | 0,996 |

As fases com normais ficaram próximas de 1 ms de GPU. Na rodada, o custo entre projeções ficou abaixo da variação observada. O teste cobre uma cena fixa com predomínio de projeção planar. O custo depende da área de encosta próxima.

`./Testar.ps1 -Grafico` passou em 37,30 s com zero falhas. A suíte inclui cinco seeds, continuidade do pigmento e da geometria, determinismo do preenchimento, orçamento de malhas, colisão, streaming e controles em janela. Reproduza as medições e capturas com `./Medir.ps1 -Perfil Leve -Campos -Capturar`.
