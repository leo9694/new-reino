# Direção artística

A floresta usa verdes frios nas sombras e verdes amarelados no sol, copas arredondadas em volumes sobrepostos e clareiras que alternam campos e bosques. No deserto, areia dourada, cactos verde-acinzentados e pedras quentes acompanham dunas alongadas. Entre os dois, as cores, o relevo e a vegetação seguem o peso climático.

A aparência pintada vem das cores de vértice, do contraste entre faces, do grão procedural discreto e da perspectiva atmosférica. Todos os objetos de cena são gerados em tempo real a partir de primitivas construídas em código. A direção seguiu a descrição e as paletas do anexo textual disponível.

Capturas produzidas pelo renderizador Compatibility no perfil Leve a 1280 × 720.

- [Floresta baixa](screenshots/floresta.png)
- [Deserto](screenshots/deserto.png)
- [Transição](screenshots/transicao.png)


O refinamento das formas, materiais e composições de vegetação está documentado com novas capturas. [Vegetação](VEGETACAO.md)


## Paisagem v4

A floresta baixa recebe verdes mais frios nas encostas sombreadas, prados quentes e terra castanha nas áreas expostas. No deserto, luz de areia dourada, recortes de argila e pedra avermelhada distinguem cristas e áreas secas. A aridez introduz gradualmente solo seco, reduz a presença de árvores e aumenta a de plantas secas. O peso climático contínuo mistura os pigmentos de base em toda a faixa de transição.

O terreno mantém a grade de 33 × 33 por chunk. A floresta usa baixios suaves e contrafortes. No deserto, cristas assimétricas seguem um eixo de vento alongado, com escarpas reservadas à combinação de altitude e crista. As amostras de altura e cor continuam em coordenadas globais. A composição usa bosques e clareiras já determinísticos e dá maior presença a rochas expostas. Ao localizar uma região em **F1 → Dados**, o motor pontua 16 rumos por abertura do primeiro plano, enquadramento lateral e recuperação do horizonte.

A paleta central reúne solo, rocha, madeira, folhagem e cactos. As manchas em duas escalas, a inclinação e a incidência aproximada das encostas entram na cor por vértice. O solo mantém um único grão procedural de 64 × 64, compartilhado e repetido sem emenda. O céu, a única luz direcional e a névoa de profundidade são nativos do Compatibility.

Em **F1 → Arte**, ajuste saturação, contraste, temperatura solar, névoa, variação do terreno, força da paleta e visibilidade da transição. A visibilidade regula a secagem cromática intermediária. A interpolação entre biomas permanece contínua. Ajustes de névoa e temperatura são imediatos ao aplicar. Os controles de pigmento repintam os chunks mantendo a posição e a seed. O seletor de perfil é o mesmo da aba Gráficos.

[Floresta v4](screenshots/arte_floresta.png) · [Deserto v4](screenshots/arte_deserto.png) · [Transição v4](screenshots/arte_transicao.png) · [Benchmark da paisagem](ART_PERFORMANCE.md)


A revisão de sombras acrescenta projeção solar de curto alcance e contato no chão. [Sistema de sombras](SOMBRAS.md)

## Marco A — Painterly Fantasy

A [referência visual](reference/painterly-fantasy.png) orienta o contraste entre prados luminosos, sombras frias, rocha azulada e planos que clareiam ao longe. Na floresta, o verde amarelado aparece nas áreas mais abertas e o verde frio nas áreas úmidas e sombreadas. No deserto, areia ocre clara e argila quente deixam o contraste frio concentrado nas faces que recebem menos sol. A transição mistura os pigmentos pelo peso climático contínuo.

A [paleta do mundo](../rendering/world_palette.gd) aplica essas escolhas por posição global, altitude, umidade, inclinação e orientação da encosta. O terreno armazena o pigmento em UV2 e o shader decodifica a cor por vértice antes da interpolação. A pincelada direcionada usa uma textura procedural de 64 × 64 compartilhada. O perfil Ultra Leve dispensa essa amostra, mantendo a paleta e as rampas de luz.

O [shader compartilhado](../rendering/painterly.gdshaderinc) usa uma rampa de luz suavizada, realces quentes e sombras frias. A atenuação da luz direcional preserva a sombra projetada. Solo, objetos sólidos e folhagem reutilizam materiais com o mesmo sombreamento. Céu e névoa nativos dão profundidade.

Em **F1 → Pintura**, alterne **Painterly ativo** para comparar os acabamentos com a mesma câmera, seed e geometria. Ajuste a força, a suavidade da luz e as cores do sol e da sombra. O Marco A muda a aparência dos materiais. [Capturas dos dois biomas em cinco seeds](screenshots/painterly_seeds.png) · [Comparativo de desempenho e imagens antes e depois](PAINTERLY_PERFORMANCE.md)

A fantasia estilizada painterly orienta os próximos biomas. Cor, forma, material e composição devem resultar de regras procedurais. Use floresta baixa e deserto como referência de qualidade e meça o custo de cada novo recurso na Intel UHD.

## Paisagem e vegetação v5

A floresta combina prados verdes, áreas sombreadas azuladas e trilhas ocres que conduzem o olhar entre colinas. Os vales separam as colinas e expõem degraus de rocha. Lajes oblíquas nas vertentes servem de marcos visuais. No deserto, dunas e mesas se alternam, com areia quente, faces violetas e vegetação esparsa nas áreas de menor inclinação.

As árvores ganham troncos curvos, raízes aparentes e ramificações que sustentam volumes de folhagem menores. Arbustos frios e flores claras criam pontos de destaque nas bordas de clareiras. A pincelada tem contraste moderado para deixar o relevo legível. O fundo usa nuvens de bordas suaves, cadeias distantes azuladas e névoa que preserva o contraste no plano médio.

[Comparativo visual, implementação e desempenho](PAISAGEM_V5.md)


## Acabamento das superfícies

Mantenha a cor dos sólidos em gradientes por vértice. Use manchas grandes para organizar a leitura do terreno à distância e reserve o grão para a visão próxima do chão. Na floresta, use verdes frios na base das copas, ocre na trilha e azul nas fraturas de rocha. No deserto, deixe a areia contínua e concentre terracota e violeta nos recortes. [Comparativo do acabamento](ACABAMENTO_PAINTERLY.md)


## Campos instanciados

Organize a grama perto do jogador em manchas com clareiras e trilhas legíveis. A cor do chão sustenta a leitura da vegetação à distância. Em relevo inclinado, use projeção triplanar de perto e mantenha o micro-relevo fosco. [Implementação e medições](CAMPOS_PAINTERLY.md)


## Materiais por receita

Use traços e formas de relevo próprios de cada material. Nas encostas próximas, reserve a projeção triplanar para rochas. Mantenha madeira, folhas e areia foscas, com normais moderadas. Confira as receitas em esfera, placa ou cilindro e compare o material no terreno antes de aplicar uma revisão. [Laboratório e benchmark](MATERIAIS_PROCEDURAIS.md)

## Flora procedural

Os genomas guardam paleta, receita de material e parâmetros de copa, tronco, folhas, flores e frutos. A floresta favorece pigmentos de verde-sombra a verde-dourado. No deserto, a seleção ecológica favorece o armazenamento de água e folhas menores, e a representação futura deve privilegiar silhuetas baixas e materiais da biblioteca procedimental. Use alturas, proporções e estruturas do genoma para distinguir espécies. A primeira entrega valida os genomas e a ecologia antes de ampliar a geometria em jogo. [Referência da flora](FLORA.md)

### Morfologia e tecidos na Flora 2.0

Compare silhuetas sob a mesma câmera e escala antes de julgar pigmentos. Copas em cone, coluna, guarda-sol e andares têm perfis radiais distintos. As folhas usam uma nervura central, variações laterais desenhadas no UV e perfis da geometria que mudam conforme o genoma. Pétalas recebem pigmento mais forte no bordo e dobras radiais. Casca, musgo e suculentas têm modelos de máscara próprios.

As formas usam cores coordenadas em HSV, luz quente e sombra fria. Idade e estresse atuam sobre o fundo de pigmento sem regenerar as máscaras genéticas. [Flora 2.0](FLORA.md#flora-engine-20)

## Litoral procedural

No mundo finito, a areia acompanha o relevo do litoral e a água usa azuis frios. A cor do oceano responde à mesma luz que a mata, o céu e os rios. A comparação **F1 → Pintura** continua disponível para o mesmo terreno.

## Clima e estações

As nuvens ganham corpo e tons mais frios quando a cobertura aumenta. A chuva usa traços translúcidos próximos à câmera, a água ondula e o solo escurece progressivamente. A estação modifica a luz e o sub-bosque, enquanto a fenologia de cada genoma controla a aparência das plantas acompanhadas.

Na estabilização, a chuva passou a usar bordas mais suaves e pigmento mais frio à noite. O comparativo usa a mesma seed, câmera, horário e intensidade, com o acabamento inicial acima e a revisão abaixo. [Chuva noturna](screenshots/estabilidade_chuva_noturna.png)

O solo próximo recebe um toque de pigmento mais quente em misturas argilosas. Água armazenada e matéria orgânica escurecem a superfície de forma gradual. A folhagem distante usa os materiais compartilhados. Os exemplares próximos usam os estoques de flores e frutos para representar a estação.

## Variação genética da flora

Famílias agrupam anatomias relacionadas sem uniformizar a silhueta. Porte, pigmento e vigor variam dentro da espécie. Compare a anatomia, os tecidos e as paletas em F1 → Flora. Ecótipos e variedades usam o mesmo desenho de base, com ajustes pequenos de porte e cor. [Catálogo global](GLOBAL_FLORA.md)

Na estabilização 2.0, a projeção de cobertura respeita a inundação desde a primeira publicação e restaura a cobertura base dos chunks que saem do experimento. A cena mantém a paleta Painterly Fantasy e o comparador em F1 → Pintura.

Na etapa 15, encostas, dosséis e solos distinguem as 12 províncias. A paleta baixa em direção às sombras frias, o gelo clareia o relevo, e a emissão noturna fica concentrada em órgãos da flora luminescente. [Galeria da cena jogável](REGIONAL_BIOMES.md#travessia-3d)
