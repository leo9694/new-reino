# Catálogo genético global da flora

## Auditoria

O checkpoint `global-flora-base` preserva as 200 espécies existentes e seus IDs de 64 bits. O campo de origem do gerador entra nos IDs históricos. Ele permanece como metadado de migração. Há um catálogo por população, e o laboratório recriava as mesmas definições por seed. A busca de fundadores percorria o catálogo ao trocar de região. A flora já persiste por WorldID em células esparsas.

## Identidade e herança

As 200 espécies mantêm o ID histórico, a anatomia, as receitas de tecidos e os valores fundamentais da seed. O campo de bioma histórico descreve a procedência. A busca por ID retorna a mesma definição em qualquer ambiente. Para definições futuras, `Registry.species_id` reserva uma faixa separada usando a seed e um número de catálogo. A pasta do mundo continua identificada pelo WorldID do gerenciador de saves.

O catálogo classifica as formas existentes em 20 famílias e até cinco gêneros por família. A seed do mundo gera o vetor ancestral de cada família. O gênero combina 70% desse vetor com 30% de especialização própria. A espécie retém 76% do vetor do gênero e introduz 24% de variação própria. Os quatro componentes modulam preferência térmica, demanda hídrica, porte e reprodução. As demais características físicas e ecológicas usam as receitas anteriores.

O ecótipo local distingue típico, xérico e ribeirinho por aridez e proximidade da água. O xérico atenua levemente a demanda hídrica e reduz o porte. O banco de sementes guarda a proporção das variedades A e B. As sementes levam a variedade da coorte pela dispersão e a germinação usa essa proporção; uma única variedade representativa por coorte limita o estado persistido. Em registros anteriores, a variedade de origem é regenerada por seed e célula. O indivíduo representado usa espécie, posição, nascimento e vaga da célula; seus ajustes de porte e pigmento reutilizam a malha. Ciclo sazonal, vigor e tecidos continuam avaliados pelos sistemas de clima, fenologia e recursos.

## Índices, habitats e persistência

O registro de produção acomoda 1.000 espécies, 12 espaços para associações e 128 faixas indexadas por temperatura, aridez e condição aquática. As células novas consultam apenas o intervalo pertinente. A raridade é filtrada em regiões de 8 × 8 células, com cache de até 32 regiões. Os dois biomas atuais podem compartilhar as mesmas espécies generalistas, enquanto a baixa compatibilidade exclui especialistas de ambientes impróprios. Um fundador adicional por célula pode entrar por afinidade fora da faixa nativa. A dispersão posterior continua sujeita ao habitat e à disponibilidade de espaço.

Os snapshots antigos mantêm a estrutura de espécies e o estado dos recursos. Uma coluna opcional registra a variedade ativa e a proporção no banco. As remessas mais antigas com quantidade escalar têm leitura compatível. A etapa mantém os limites de células residentes, reservas e filas. O compartilhamento de texturas inclui a versão independente de tecidos. O de malhas inclui versão da anatomia, fase e LOD. Ambos são gerados por demanda e reaproveitados pelas variedades e ecótipos sob a mesma morfologia.

## Laboratório

- **F1 → Flora** filtra por família, gênero, bioma e raridade. A ficha exibe parentesco, composição ancestral, afinidade, características ecológicas e potencial por tecido.
- **Comparação botânica 3D** usa dois exemplares. Inclui comparação por parentesco, variantes, ecótipos, receita anterior, idade, saúde, estresse, silhueta e paletas.
- **Distribuição genética mundial** mostra os biomas, potencial, ecótipos, variedades de origem, raridade e associação. A população e a diversidade são mapas separados das células efetivamente residentes. A amostragem potencial de 32 × 32 usa relevo e clima; os cursos d’água menores dependem da resolução hidrológica dos chunks.
- **F1 → Desempenho** exibe coortes processadas, espécies residentes, consulta de fundadores, malhas, texturas, memória, fila, chamadas de desenho e taxa de acerto dos caches.

[Captura do comparador em Compatibility, com ecótipo típico à esquerda e xérico à direita](screenshots/genoma_ecotipos.png).

## Validação e preparação da etapa 15

O cenário isolado de três células testa integridade dos estoques, herança, limites e leitura dos snapshots em 1, 10 e 100 anos. Três de cinco seeds ficaram sem coortes ao fim do ensaio; as duas restantes ficaram com uma e duas coortes. A persistência da diversidade em regiões conectadas continua sem aprovação. O ensaio sintético mantém o catálogo de produção com 200 espécies. A busca do intervalo por chave mantém custo baixo, enquanto a lista de candidatas cresce com o número de espécies ecologicamente parecidas.

A regressão com `Testar.ps1 -Rapido -Grafico -CapturarGenoma -TempoGrafico 300` concluiu 22 testes com sucesso. O comparador gráfico exibiu a mesma malha com diferença de porte para o ecótipo xérico e textura disponível. O mapa verificou separadamente habitat projetado e indivíduos residentes.

Permanecem para validação a circulação hídrica entre bacias, a diversidade a longo prazo em regiões conectadas, a ocupação de macrorregiões descarregadas e o orçamento de 2 ms em saltos temporais. As variedades são duas classes herdadas de coorte; os ecótipos atuais são expressões locais, sem gametas, cruzamento ou linhagens de ecótipos persistidas.

## Benchmark gráfico

Godot 4.7.2 Standard, Compatibility, Intel Core i5-1235U, Intel UHD com driver 32.0.101.7088, 16 GB de RAM e Windows 11. Comando `Medir.ps1 -Perfil Leve -Ceu -Solo`, 1280 × 720, seed 28491, raio 3, sombras e densidade iguais. O teste mede áreas fixas nos dois biomas, travessia de 128 m e um salto de 14 dias. Os números representam passagens individuais e incorporam variações de carga do processo.

| Cenário e métrica | Checkpoint `ed35c39` | Genética inicial | Versão final `6741a5f` |
| --- | ---: | ---: | ---: |
| Travessia, FPS médio | 71,43 | 85,70 | 93,31 |
| Travessia, 1% low | 24,75 | 31,57 | 32,50 |
| Travessia, p95 / p99 de quadro | 22,27 / 31,82 ms | 17,16 / 25,02 ms | 16,98 / 23,59 ms |
| Travessia, chamadas de desenho | 177,0 | 177,4 | 177,3 |
| Travessia, p95 / pico ambiental | 0,86 / 4,92 ms | 0,68 / 2,53 ms | 0,60 / 3,84 ms |
| Salto de 14 dias, FPS médio | 67,17 | 84,58 | 106,55 |
| Salto de 14 dias, p95 / p99 ambiental | 3,24 / 4,47 ms | 4,85 / 7,09 ms | 3,29 / 6,25 ms |
| Salto de 14 dias, coortes na consulta regional | 1.114 | 1.644 | 1.455 |
| Geração média de 98 chunks | 201,65 ms | 184,79 ms | 185,26 ms |
| Pico de RAM do processo | 480,8 MiB | 483,9 MiB | 486,1 MiB |

O pico ambiental no salto final foi 8,69 ms. A meta rígida de 2 ms segue aberta. O FPS médio da travessia ficou acima de 90 e o 1% low ficou abaixo de 60 FPS. As 76 verificações de colisão da travessia passaram. O roteiro mediu o tempo integrado de quadro; CPU, GPU e taxa de acerto dos caches ficaram fora dessa comparação. Havia outra instância do jogo aberta durante a medição, portanto as diferenças de FPS incluem o efeito da carga da máquina.

## Escala sintética headless

Cada linha mede a criação do catálogo, a diferença de memória estática do Godot e a média de 2.048 consultas por ID e faixa ambiental. A seleção regional compara 32 regiões sem cache com 128 consultas usando o cache. O passo ecológico começa com a quantidade indicada de coortes em uma célula e avança 32 dias. A lista grande que aparece nos catálogos sintéticos representa muitas definições com nichos sobrepostos.

| Definições | Criação | Memória adicional | Consulta | Candidatas médias | Seleção sem / com cache | Passo com 4 / 24 coortes |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 200 | 61,70 ms | 1,60 MiB | 2,15 µs | 104,7 | 174,3 / 1,0 µs | 238 / 657 µs |
| 500 | 149,33 ms | 3,94 MiB | 1,96 µs | 263,4 | 484,1 / 1,0 µs | 247 / 683 µs |
| 1.000 | 287,51 ms | 7,86 MiB | 1,49 µs | 529,7 | 896,7 / 0,9 µs | 240 / 607 µs |
| 2.400 | 774,90 ms | 18,85 MiB | 2,52 µs | 1.263,9 | 2.228,8 / 0,8 µs | 235 / 1.033 µs |
| 5.000 | 1.742,04 ms | 39,32 MiB | 1,42 µs | 2.626,6 | 6.109,3 / 0,8 µs | 178 / 897 µs |
| 10.000 | 3.320,86 ms | 77,75 MiB | 2,50 µs | 5.243,4 | 14.178,8 / 1,7 µs | 430 / 998 µs |

Pré-calcular a chave de raridade preservou os resultados das seeds históricas e reduziu o trabalho de ativação. Com 1.000 definições, a seleção sem cache levou cerca de 0,90 ms na última rodada. Com 10.000 definições, a seleção sem cache levou 14,18 ms e excedeu o orçamento experimental. Esses extremos representam um único nicho carregado de espécies sobrepostas e foram usados somente em teste.
