# Arquitetura

| Área | Responsabilidade |
| --- | --- |
| `core/` | Seeds versionadas, funções matemáticas e configurações |
| `procedural/terrain/` e `procedural/biomes/` | Geografia, clima e distribuição independentes da árvore da cena |
| `procedural/geometry/` | Grade incremental, topologia, normais e malhas orgânicas |
| `procedural/biomes/climate_grid.gd` e `seasons.gd` | Atmosfera regional, transporte, calendário sazonal e microclimas |
| `world/` | Fila, tarefas incrementais, cache espacial e colisões |
| `rendering/` | Paleta, textura matemática, atmosfera, MultiMesh e LOD |
| `scenes/`, `controllers/` e `debug/` | Composição, movimento e inspeção |
| `tests/` e `benchmarks/` | Testes headless e medição gráfica reproduzível |

O mundo principal combina uma envoltória costeira contínua e o relevo regional existente. Os manifestos em `user://worlds` guardam a receita e as versões por WorldID. A origem visual pode mudar sem alterar a receita, os portais hidrográficos ou as chaves ecológicas. O relógio, as posições e as alterações de flora e água são salvos separadamente dos recursos procedurais. [Geografia e persistência](WORLD_FOUNDATION.md)

A tarefa climática publica o estado de uma hora após processar a grade em lotes. Água e flora usam essa hora publicada e o calendário global. A renderização usa uma amostra local interpolada. Os ensaios do laboratório criam amostras próprias. [Clima e estações](CLIMATE.md)

Solo e recursos biológicos compartilham a célula de flora. O passo ordena balanço hídrico, decomposição, competição entre coortes e alocação de tecidos. A vista regional agrega estoques residentes, e o diário por WorldID guarda o estado sem gravar dados de renderização. [Solo e recursos biológicos](SOIL_RESOURCES.md)

Cada bacia lagunar recebe chuva, evaporação e recarga de base da amostra atmosférica na sua região. O relógio limita o avanço ao instante climático publicado. Depósitos de sementes de células descarregadas entram no mesmo registro versionado da população, que pode conter apenas sementes até a primeira visita. A carga entrega cada data de dispersão uma só vez em memória e a próxima gravação publica população e depósitos remanescentes em conjunto.

## Streaming e memória

O mundo usa chaves `Vector2i` para chunks de 64 m. O gerenciador calcula a janela desejada por distância de Chebyshev. O raio de descarregamento tem um chunk a mais que o de geração. Chunks nessa faixa ficam ocultos e podem voltar ao campo de visão sem regeneração. A fila prioriza proximidade e direção. Uma tarefa perde prioridade quando sai da janela ou quando um chunk vizinho muito mais urgente surge na fila.

Alturas, normais, cores e distribuição são feitas incrementalmente na thread principal, com orçamento aproximado de 1,8 ms por fatia de cálculo. O fim de um chunk publica a malha e, para a vizinhança de raio 1, a colisão. Os lotes de natureza são publicados progressivamente. A troca de recursos e a preparação de uma malha pela primeira vez têm custo próprio e podem ultrapassar o orçamento de cálculo.

No perfil Leve, até 25 chunks pertencem à janela visível e até 49 podem ficar retidos. O raio configurável é limitado a 4, com máximo de 121 retidos. Chunks fora da retenção são liberados junto com seus lotes. O banco de variantes permanece limitado por categoria e nível de detalhe, e cada chunk tem fabricação independente da ordem de visita.

## Coordenadas e colisões

As malhas têm vértices locais. O mundo lógico soma uma âncora inteira ao deslocamento visual. Após 1.024 m de deslocamento em qualquer eixo, terreno e explorador mudam para uma nova âncora na mesma atualização. A amostragem continua global, e o identificador de cada chunk permanece o mesmo.

A colisão nativa usa a mesma grade e diagonal da malha visual. Exige uma vizinhança de 3 × 3 chunks. Uma guarda de movimento impede avançar a pé para uma posição cuja colisão ainda está na fila. A câmera livre pode atravessar a área em preparação.

A recentralização preserva precisão na cena. As coordenadas inteiras e o ponto flutuante da Godot e do FastNoiseLite ainda delimitam a extensão prática. A continuidade é testada em coordenadas negativas e após deslocamentos superiores a 1 km. As visualizações de raio menor recorrem à perspectiva atmosférica conforme o terreno se aproxima do limite de renderização.

A cena finita de referência continua disponível em `scenes/terrain_demo.tscn`. [ArrayMesh](https://docs.godotengine.org/en/4.7/classes/class_arraymesh.html) · [HeightMapShape3D](https://docs.godotengine.org/en/4.7/classes/class_heightmapshape3d.html) · [MultiMesh](https://docs.godotengine.org/en/4.7/classes/class_multimesh.html)

## Flora procedural

`procedural/flora/` reúne catálogo, genoma, recursos do solo, adequação de habitat e simulação. O catálogo é derivado da seed uma vez por experimento. As células de 32 m usam o clima e os dados de rio e lago do motor existente. Idade e reprodução são atualizadas em dias lógicos. A dispersão acumula as chegadas e aplica os depósitos depois que todas as populações foram atualizadas.

A aba **Flora** amostra nove células ao redor do jogador e cria um experimento separado. O relógio global também alimenta a flora viva, que publica cobertura nos MultiMeshes e até nove representantes botânicos próximos. O perfil gráfico controla a projeção. A agenda ambiental controla os lotes de água, ecologia, projeção, luz e gravação. [Algoritmos e resultados](FLORA.md)

### Flora 2.0

O catálogo deriva o DNA visual em um fluxo independente do sorteio ecológico. O gerador morfológico monta geometrias e UVs de tecidos, e o gerador genético calcula máscaras em CPU. O cache em `rendering/botanical_cache.gd` compartilha as máscaras entre estados de vida e mantém até oito bancos de textura, 18 malhas e quatro pedidos pendentes. A cena publica os recursos gráficos prontos na thread principal.

O laboratório isola cenários de abundância e armazena coortes esparsas por célula e seed. Passos diários, semanais e mensais usam dias inteiros. A retomada com a mesma sequência de passos reproduz o estado. Os exemplares de inspeção usam morfologia nova. A distribuição contínua em MultiMesh ainda usa seu gerador anterior.

### Flora genética global

`Catalog` gera as definições históricas e `Registry` indexa os mesmos objetos por espécie, gênero, bioma e faixas ambientais. A simulação e o laboratório principais compartilham o catálogo. A identidade da espécie segue nas coortes, no banco de sementes e nos recursos. As células ativas guardam as duas variedades em proporção no banco, com leitura dos registros anteriores. [Decisões e limites](GLOBAL_FLORA.md)

A estabilização 2.0 detalha a [integração](SYSTEM_INTEGRATION.md), [propriedade de estados](DATA_OWNERSHIP.md) e [ordem dos passos](SIMULATION_PIPELINE.md). A projeção de flora prepara a janela em fatias e publica a visão após percorrê-la.

O atlas regional é derivado da receita do mundo e compartilhado entre relevo, streaming, clima, hidrologia, ecologia, mapa e minimapa. A receita clássica é mantida para os mundos já salvos. [Atlas e contratos da expansão](REGIONAL_BIOMES.md)
