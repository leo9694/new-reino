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
