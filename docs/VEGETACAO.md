# Vegetação procedural

A revisão trabalha sobre a floresta baixa e o deserto existentes. A geografia e a distribuição de rochas continuam usando o algoritmo do mundo v2. A composição e a aparência das plantas usam a versão de vegetação v3. A comparação com a revisão anterior produziu o mesmo SHA-256 para vértices, normais, cores de terreno e posições de rochas em cinco seeds e três chunks por seed.

## Floresta e deserto

Cinco formas de árvore compartilham uma família de troncos com base alargada e eixo curvo. Há uma árvore baixa arredondada, uma média, uma espalhada, uma jovem esguia e uma forma arbustiva. O tronco e os ramos entram nas duas a quatro massas assimétricas da copa. As normais combinam a face e a curvatura do volume. O gradiente de vértices usa sombras verdes frias, meios-tons de oliva e luz quente. Manchas matemáticas suaves e uma variação de tinta por instância quebram a repetição.

Os três cactos incluem formas com um braço, três braços escalonados e vários caules baixos. Os segmentos se curvam em torno do eixo e as costelas se formam por variações pequenas de raio. Rosetas, tufos de grama curvos, flores em manchas, arbustos verdes, galhos secos e tufos secos ocupam as camadas de apoio.

## Composição e desempenho

A posição de cada candidato vem de uma célula global com deslocamento estável. Dois campos com escalas diferentes controlam bosques e clareiras. Um campo mais fino, mais restrições de umidade e inclinação, seleciona as manchas de flores. A vegetação seca usa ocupação esparsa. A altura de cada planta é interpolada no próprio triângulo do terreno.

Cada combinação de categoria, forma e LOD tem uma malha compartilhada em memória. Os MultiMeshes são agrupados por chunk e forma. Distância e densidade controlam a representação. A fila publica lotes do chunk prioritário enquanto há tempo no orçamento do frame, o que reduz a espera pelas formas adicionais. O LOD reduz anéis, lados e volumes mantendo as proporções da forma. As plantas baixas têm alcance curto. Sombras dinâmicas opcionais ficam reservadas para árvores, cactos e rochas.

## Controles

Em **F1 → Vegetação**, aplique separadamente a densidade de árvores e cactos, arbustos, flores e vegetação baixa. Os controles **Vegetação secundária** e **LOD da vegetação** respondem imediatamente. Ajuste a variação de escala e a intensidade de agrupamento e selecione **Regenerar composição vegetal**. A distribuição é reconstruída no local atual, com a mesma seed.

[Floresta](screenshots/vegetacao_floresta.png) · [Detalhe de árvore](screenshots/vegetacao_detalhe_floresta.png) · [Deserto](screenshots/vegetacao_deserto.png) · [Detalhe de cacto](screenshots/vegetacao_detalhe_deserto.png) · [Transição](screenshots/vegetacao_transicao.png)


[Benchmark por camada e comparação dos três perfis](VEGETACAO_DESEMPENHO.md)

## Acabamento de malhas v2

O catálogo de malhas do mundo aberto usa chanfros curvos nas rochas próximas. As normais seguem a inclinação da pedra entre os anéis e preservam os planos mais largos. Copas, troncos, cactos e cogumelos ganharam mais segmentos próximos. As folhas largas de grama e agave ganharam nervuras em relevo e uma transição de cor que acompanha a dobra.

A biblioteca reaproveita vértices sempre que posição, normal, pigmento e coordenada do material coincidem, com pelo menos 20% de redução no número de vértices da malha para justificar o índice. A cena mantém as mesmas posições, densidades, materiais compartilhados e lotes MultiMesh. As distâncias de LOD e a quantidade de triângulos dos níveis intermediário e distante foram preservadas.

[Árvores antes](screenshots/acabamento_floresta_antes.png) · [Árvores depois](screenshots/acabamento_floresta_depois.png) · [Cacto antes](screenshots/acabamento_deserto_antes.png) · [Cacto depois](screenshots/acabamento_deserto_depois.png)

Comparação com a base `2a3217c` na seed 28491, 1280 × 720, perfil Leve, raio dois e sombras ativas. Godot 4.7.2 Compatibility, Intel UHD OpenGL 3.3 (32.0.101.7088), Core i5-1235U e Windows 11. Um percurso por versão com `Medir.ps1 -Perfil Leve -Vegetacao -Capturar`. A revisão usou também `-Ceu` para elevar de 14 para 24 segundos a espera do streaming. As capturas das nuvens ocorrem depois do percurso medido.

| Vista | FPS antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) | Primitivas |
| --- | ---: | ---: | ---: | ---: | ---: |
| Floresta | 120,12 → 118,29 | 8,33 → 8,45 | 8,78 → 9,52 | 9,04 → 15,60 | 140.378 → 157.852 |
| Deserto | 120,24 → 110,33 | 8,32 → 9,06 | 8,90 → 14,51 | 9,21 → 18,30 | 83.414 → 91.842 |
| Transição | 115,98 → 107,71 | 8,62 → 9,28 | 12,51 → 15,57 | 15,73 → 21,32 | 77.976 → 82.736 |
| Travessia de 128 m | 119,15 → 108,78 | 8,39 → 9,19 | 8,86 → 15,19 | 11,77 → 18,00 | 95.028 → 102.352 |

O pico de RAM residente passou de 409,4 para 423,4 MiB. A média de geração de 60 chunks passou de 108,19 para 75,59 ms, com colisão disponível nas 76 amostras. O maior quadro da travessia passou de 27,48 para 43,49 ms. A suíte `Testar.ps1 -Grafico` passou em 152,58 s.
