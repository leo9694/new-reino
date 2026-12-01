# Algoritmos

| Componente | Técnica | Custo |
| --- | --- | --- |
| Seeds | Hash estável de seed, versão, categoria UTF-8 e coordenada inteira. A Fase 01 usa v1. O mundo contínuo usa v2. | Linear no tamanho do identificador da categoria |
| Macrogeografia | Simplex fBm a 0,00155 por m para bacias e elevações, com ridged noise ponderado por smoothstep para cadeias e cristas. | Duas oitavas em cada campo por amostra |
| Região e superfície | Colinas recebem deslocamento de domínio de até 25 m. A camada local tem amplitude baixa. | Oitavas regionais ajustáveis e uma oitava por campo auxiliar |
| Dunas e cânions | Ruído rotacionado e alongado em um eixo, modulado pela deformação regional. Depressões estreitas recortam áreas altas em deserto. | Duas oitavas para a duna e operações constantes para assimetria de crista e escarpa |
| Clima | Mapas independentes de calor e umidade. Temperatura sofre redução com altitude. Inclinação, umidade e cobertura modulam crescimento e exposição. | Número fixo de amostras de baixa frequência |
| Transição | Smoothstep em aridez combinada a partir de calor e umidade. O peso resultante mistura relevo, cor e chances de objetos. A largura é configurável. | Constante após amostrar os campos |
| Heightmap | 33 × 33 vértices por chunk, passo de 2 m, dois triângulos por célula. Um anel externo fornece diferenças centrais idênticas nas bordas. | Quadrático no número de células por lado |
| Cor do terreno | Máscaras de umidade, altitude, inclinação, manchas e peso de deserto. Grão periódico 64 × 64 gerado em memória. | Constante por vértice e uma amostra de textura por pixel |
| Natureza | Jitter determinístico em células globais de 8, 4 e 2 m. Chance, grupo, tamanho, rotação e ordem visual usam fluxos aleatórios locais. Bordas e sementes independem dos perfis. | Linear no número de células amostradas |
| Geometria natural | Tubos curvos de raio variável para troncos, braços e galhos, volumes facetados e deformados para copas e rochas, lâminas e pétalas coloridas para cobertura. | Linear nas faces da variante |
| LOD de objetos | Três variantes reutilizadas por categoria, escolhidas por distância ao centro do chunk e histerese. Densidades de renderização selecionam prefixos em ordem pseudoaleatória fixa. | Linear nos grupos visíveis ao rever as distâncias |
| Mapa | Raster 64 × 64 amostra o mesmo mundo em uma área de 512 × 512 m, em fatias. Contornos e jogador são desenhados por cima. | Linear nos pixels, sob demanda |

Cada célula pertence a um único chunk. A posição do objeto fica no interior da célula e a altura é interpolada no mesmo triângulo usado para renderização e colisão. Pedras e flora são decorativas. A máscara climática define árvores verdes somente em pontos com peso florestal positivo. A busca por regiões percorre anéis de candidatos em ordem determinística e retorna o ponto de melhor aproximação se o peso alvo não ocorrer no raio pesquisado.

O banco gera até 57 malhas em memória, com cinco formas de árvore, três tipos de cacto e variantes de apoio em três níveis. Os campos de ruído e clima preservam os substreams v2. A distribuição vegetal usa v3. A composição de alturas e cores do mundo usa a versão de paisagem v4. [Detalhes da vegetação](VEGETACAO.md)

A garantia de reprodução se aplica à mesma seed, parâmetros, versão do algoritmo e build da Godot. A comparação binária entre versões ou arquiteturas distintas depende da precisão e da implementação nativa. [FastNoiseLite](https://docs.godotengine.org/en/4.7/classes/class_fastnoiselite.html)
