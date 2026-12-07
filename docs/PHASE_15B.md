# Etapa 15B — Diversidade visual e validação

## Marco A — Checkpoint e matriz inicial

A base jogável está no commit `da33e54`. As cenas finitas, os WorldIDs e os estados ecológicos seguem como referência. A medição regional dessa base está no [relatório visual](BIOME_VISUAL_OVERHAUL.md). A matriz a seguir resume as evidências das [validações da fundação](WORLD_STABILITY_REPORT.md), [estabilização 2.0](WORLD_STABILITY_2.md), [biomas regionais](REGIONAL_BIOMES.md) e [roteiros de teste](TESTING.md).

| Escopo | Estado inicial | Evidência e lacuna |
| --- | --- | --- |
| 1–3 · Terreno, streaming, renderização e materiais | Aprovado por regressão | Colisão, costuras, limite de mundo, LOD, cache, materiais periódicos, comparação Painterly e Compatibility. Falta medir a exploração da versão regional por 30–60 minutos. |
| 4 · Hidrologia e água | Parcial, gate integrado reprovado | A auditoria de lagos e rios e o balanço local passaram. Atmosfera, solo e bacias continuam com unidades e fluxos de fronteira distintos. |
| 5 e 7 · Flora, reprodução e retomada | Parcial | Ensaios de coortes, regeneração, dispersão, recarga e remessas foram executados. Falta equivalência entre trajetórias com diferentes Simulation LODs. |
| 6 e 8 · Tempo, geografia e saves | Aprovado por regressão | Relógio, pausa, recarga, fronteiras de 64 km e isolamento por WorldID. |
| 9 · Scheduler | Gate experimental reprovado | Picos acima de 2 ms e atraso após saltos. Reavaliar filas e p99. |
| 10 e 11 · Clima, estações e neve | Parcial | Grade, chuva, vento, neve visual, calendário e sazonalidade amostrados. Sem balanço de neve transportada entre células e bacia. |
| 12–13 · Solo, água, NPK e recursos | Aprovado localmente | Balanços, ciclos e consumo verificados em redes pequenas e parcelas seculares. Falta sustentabilidade conectada nos 12 biomas e contabilização volumétrica entre sistemas. |
| 14 · Genética e raridade | Parcial | IDs, parentesco, filtro e compartilhamento exercitados. Falta verificar persistência de raras em escala regional e a correspondência visual entre regiões. |
| 15 · Atlas, flora assinatura e minerais | Parcial | 12 destinos em jogo, catálogo regional e copa em três LODs verificados. Sem auditoria de famílias minerais por bioma, cobertura foto a foto de flora assinatura nem comparação intrabioma e sazonal completa. |
| Sistemas combinados · Memória, 1% low e equilíbrio | Parcial | A base teve 24,96 FPS no 1% low da travessia regional. A varredura de cache limita retenção local. Falta ensaio longo com as combinações regionais alteradas e custo metabólico específico de formas fantásticas. |

## Direção artística

As referências enviadas orientam a separação entre formas botânicas, estágios com flores e frutos, e minerais com facetas, veios e bases rochosas. A paleta do cenário segue a [referência Painterly Fantasy](reference/painterly-fantasy.png). As capturas da etapa são produzidas pelo mundo jogável.

## Implementação no mundo

- **Cristais.** Os 12 biomas têm 72 receitas ao todo, cada uma com três LODs. Cada bioma dispõe de seis combinações de pigmentos, quatro famílias geométricas, três agrupamentos e três materiais. Há prismas, placas, massas irregulares e cristais ramificados. O perfil vítreo usa translucidez de curta distância, em material compartilhado. Quartzo e minério permanecem opacos, com facetas e veios. Na floresta luminescente, os veios e os núcleos emitem à noite. Os depósitos continuam usando as posições reservadas pela geologia. A província mineral, a exposição e a umidade influenciam a receita. As duas receitas raras têm frequências nominais de 6% e 12% das posições elegíveis, antes da seleção de áreas exploradas.
- **Flora assinatura.** São quatro formas médias e quatro rasteiras por bioma, ou 96 receitas de malha. As formas médias são samambaias de estipe, hastes campanuladas, rosetas em andares e arbustos ramificados. As rasteiras incluem rosetas baixas, trifólios, almofadas e flores abertas. Nos bosques, as variantes da copa mudam distribuição dos galhos, altura da forquilha e perfil do dossel. Titãs têm três arquiteturas com raízes e copas de portes diferentes. Árvores luminosas têm ganchos pendentes e anatomia emissiva. Tundra extrema conserva formas rasteiras.
- **Ecologia e genética.** O catálogo continua com 1.000 espécies, duas variedades herdadas por espécie e três ecótipos existentes. Em lenhosas, as duas variedades agora diferem também na quantidade, alcance e inclinação dos ramos. Os frutos têm três perfis geométricos e aparecem no exemplar vivo quando a maturidade, a fenologia e a quantidade de tecido permitem. As malhas de cenário das árvores frutíferas perderam a frutificação fixa. As manchas vegetais dependem de altitude, exposição, sombra, umidade e influência das margens. A projeção consulta a cobertura e o vigor das populações, que respondem à disponibilidade de água e nutrientes. WorldIDs, estoques e SpeciesIDs permanecem compatíveis.

| Bioma | Formas dominantes de vegetação alta na receita | Pigmentos minerais |
| --- | --- | --- |
| Floresta Baixa | 5 formas de árvore | Quartzo claro, verde, ciano e azul |
| Grande Deserto | 3 formas de cacto colunar | Âmbar, dourado, terracota e cobre |
| Floresta Equatorial | 3 formas de dossel com raízes tabulares | Esmeralda, verde profundo e petróleo |
| Floresta Tropical | 2 formas de palmeira e 3 de árvore frutífera | Turquesa, coral e rosa |
| Floresta dos Titãs | 3 formas monumentais | Violeta, branco e azul |
| Floresta Temperada | 3 formas caducifólias | Cobre, âmbar e quartzo |
| Floresta Boreal | 3 formas de conífera | Branco, azul frio e ciano |
| Tundra Glacial | Vegetação baixa e esparsa | Azul-gelo, branco e ciano |
| Cordilheiras Alpinas | 3 formas de conífera em áreas compatíveis | Quartzo, violeta e azul mineral |
| Savana Dourada | 3 formas de copa aberta | Dourado, laranja e vermelho mineral |
| Pântano Ancestral | 3 formas de copa com raízes expostas | Verde-petróleo e turquesa frio |
| Floresta Luminescente | 3 formas emissivas de copa e pendentes | Turquesa, violeta, rosa e lima |

As contagens são de formas disponíveis no gerador. A presença de uma forma num ponto depende do habitat, dos lotes publicados e da distância de visão.

## Auditoria após a implementação

| Lacuna prioritária | Evidência da etapa 15B |
| --- | --- |
| Geometria e diversidade | 72 receitas minerais em três LODs, 96 receitas de sub-bosque e solo em dois LODs, 93 combinações de copa nos três LODs e 34 arquiteturas no teste da flora genética. Testes verificam geometria, reuso, orçamento, mudanças de anatomia herdada e ausência de frutos no estado vegetativo. |
| Persistência e distribuição rara | Uma coorte rara emissiva e suas variantes foram gravadas e reabertas em cada uma de três seeds. A distribuição de raras em populações conectadas continua parcial. A receita mineral é regenerada por substream determinístico. |
| Hidratação, NPK, neve, reprodução e regeneração | A suíte prolongada passou nos ensaios de até 1.000 anos. O ensaio regional ampliado verificou 36 parcelas isoladas durante 100 anos, incluindo neve, reservas finitas e recarga dos estoques. Sete parcelas terminaram sem coortes. A tundra ficou sem coortes nas três seeds. A parcela tropical da seed `63827` também zerou. Os resultados não demonstram estabilidade de comunidades conectadas. |
| Balanço atmosférico, solo e bacias | Transferência capilar local e balanços de fronteira passaram. O balanço volumétrico de ponta a ponta ainda está em aberto. |
| Áreas descarregadas, Simulation LOD e diversidade | A recarga e o recebimento de sementes fora da janela estão cobertos. A equivalência de populações e estoques entre trajetórias longas com LODs diferentes segue pendente. |
| Flora fantástica e custo metabólico | Comparação com a definição-base de 192 genomas em três seeds verificou os modificadores de biomassa e nutrientes dos gigantes e os de nutrientes e reprodução das plantas emissivas. A estabilidade de populações fantásticas em rede permanece sem ensaio dedicado. |

Na captura comparativa, o pontilhado do vidro chamava mais atenção que o conteúdo do cristal. O material final passou a usar translucidez suave nas facetas próximas, com opacidade à distância. Os minerais ganharam bases presas ao terreno e pontas secundárias mais enterradas. As flores pequenas passaram de lâminas triangulares para campânulas conectadas aos caules. A translucidez amplia a leitura das facetas e dos veios. Ela aproxima visualmente o vidro com cor e opacidade, sem cálculo físico de refração.

As prioridades de desempenho foram manter os lotes existentes, limitar as sombras das plantas rasteiras e manter o LOD mais fino próximo ao jogador. O custo de translucidez fica no material vítreo. O shader de terreno compila o trecho mineral fora da sua variante.

A repetição gráfica encontrou vegetação ausente na carga inicial de algumas regiões, até o término da fila do terreno. A geração tinha prioridade sobre a publicação de toda a flora. O streaming passou a usar os primeiros 400 µs de sua fatia de 1.800 µs para iniciar a publicação de lotes vegetais e minerais quando também há terreno na fila. O material é aplicado uma vez por lote novo. A regressão de streaming e a suíte QUICK passaram após a mudança.

## Galerias de jogo

Capturas a 1280 × 720 em Compatibility, seed `-1252060816`, sem nomes sobre as imagens. A comparação panorâmica alterna **antes / depois**. As grades de espécies e minerais seguem a ordem dos destinos do laboratório, da Floresta Baixa à Floresta Luminescente. A comparação sazonal mantém o ponto de vista e varia a fase anual da apresentação entre primavera, verão, outono e inverno. [Ordem dos biomas](REGIONAL_BIOMES.md)

| Galeria | Conteúdo |
| --- | --- |
| [Antes e depois](screenshots/phase15b/biomas-antes-depois.jpg) | Os 12 destinos, dois por linha |
| [Cristais](screenshots/phase15b/cristais.jpg) | Um depósito observado por bioma |
| [Flora assinatura](screenshots/phase15b/flora-assinatura.jpg) | Sub-bosque dos 12 biomas |
| [Flora rasteira](screenshots/phase15b/flora-rasteira.jpg) | Plantas junto ao chão, nos 12 biomas |
| [Dia e noite](screenshots/phase15b/luminescencia.jpg) | Floresta Luminescente e cristais antes e após o anoitecer |
| [Estações](screenshots/phase15b/estacoes.jpg) | A mesma vista do bosque temperado em quatro fases anuais |
| [Duas regiões de cada bioma](screenshots/phase15b/intra-bioma.jpg) | Floresta Tropical e Savana Dourada, com recorte central uniforme para ocultar o HUD |
| [Comparação entre seeds](screenshots/phase15b/comparacao-seeds.jpg) | Titãs e Luminescente na seed `-1252060816` à esquerda e `28491` à direita |

A varredura dos 12 destinos da primeira seed produziu todas as capturas do cenário, da flora média, da flora rasteira e dos minerais. A primeira execução encontrou uma falha no retorno da câmera após a foto noturna. As capturas de dois pontos dentro dos mesmos biomas e a visita da seed `28491` a Titãs e à Floresta Luminescente foram repetidas com o roteiro corrigido. A segunda seed passou com 5.797 tufos luminescentes, nenhum tufo comum e oito chunks com máscara de brilho na água.

## Desempenho e limites observados

Roteiro regional da seed `-1252060816`. A base foi medida sobre `e22784a` com a correção das palmeiras aplicada na árvore de trabalho, registrada depois como `da33e54`. A primeira medição 15B ocorreu antes da redução do alcance da flora rasteira em `b5f5e80`. Windows 11 Pro, Godot 4.7.2 Compatibility, Intel Core i5-1235U, Intel UHD, 16 GiB, perfil Leve, raio 3, 1280 × 720 e sombras ativas. As linhas de travessia usam o mesmo percurso de 128 m, entre duas preparações da janela de chunks. A execução da revisão incluiu os cenários extras `-Solo -Fundacao`, que ocorreram depois da travessia comparável.

| Medida | Base | Primeira medição 15B | Revisão de streaming |
| --- | ---: | ---: | ---: |
| Travessia, FPS médio | 77,70 | 71,64 | 101,22 |
| Travessia, 1% low | 24,96 FPS | 22,04 FPS | 36,17 FPS |
| Travessia, p95 / p99 | 22,23 / 33,59 ms | 21,80 / 33,47 ms | 15,14 / 22,44 ms |
| Travessia, fila máxima | 8 | 10 | 7 |
| Geração média dos 210 chunks | 185,68 ms | 218,54 ms | 205,75 ms |
| RAM residente de pico do processo | 626,6 MiB | 677,5 MiB | 606,6 MiB |

A primeira execução de `-Solo -Fundacao` expirou após 420 s, depois de medir a travessia, o salto e a fronteira. A RAM de pico da revisão inclui esses cenários adicionais. A travessia de 384 m no litoral desceu a 55,67 FPS de média e 16,54 FPS no 1% low, com até 24 chunks na fila, cache hídrico de 12, cache de flora de 80 e nenhuma amostra sem colisão no entorno imediato. No salto de 120 dias, o p99 ambiental foi de 10,01 ms, o pico de 12,79 ms e o centro ficou 70 dias atrás após 12 s. O orçamento ambiental de 2 ms e o alvo de 60 FPS estáveis seguem reprovados nessa execução. Uma tentativa posterior atingiu o prazo de 60 s com 44 de 49 chunks publicados na primeira área. O roteiro aceita uma janela de preparação maior para concluir as medições e mantém explícitas as filas e os tempos medidos.

A revisão completou `./Medir.ps1 -Perfil Leve -Regional -Seed -1252060816 -PreparacaoSegundos 110`. As posições fixas tiveram médias entre 111,70 e 114,21 FPS. A travessia teve zero amostras sem colisão. O p99 da fila ambiental foi de 2,71 ms e o pico de 8,75 ms. A média de quadros melhorou, com 1% low ainda abaixo de 60 FPS e geração de chunks mais cara que a base.

O roteiro inicial de exploração prolongada atravessava milhares de metros por minuto entre os destinos. Em dois minutos produziu fila de 49 chunks e quase todas as amostras de colisão ficaram indisponíveis. A janela foi minimizada antes de concluir o terceiro trecho. A repetição usa trechos contínuos a 4 m/s no entorno da Floresta Baixa, com o relógio em velocidade 8×, para medir exploração em ritmo representativo.

A repetição concluiu 600 s, cerca de 2,4 km, na build `18ab181`. Registrou **82,92 FPS de média total**. Por trecho, a média variou entre 70,57 e 92,15 FPS, o 1% low entre 26,45 e 33,30 FPS, o p95 entre 16,93 e 20,77 ms e o p99 entre 22,03 e 27,37 ms. A RAM residente chegou a 625,9 MiB. A fila de streaming chegou a nove chunks e a retenção a 64. Os caches ficaram dentro dos limites, com quatro regiões hídricas e 81 células ecológicas. As 3.006 amostras de colisão passaram. A memória estática variou de 127,83 a 135,84 MiB e terminou em 132,31 MiB. Esse intervalo cobre 10 minutos na Floresta Baixa. A extrapolação para sessões de 30–60 minutos ou percursos multibioma segue aberta.

A agenda ambiental encerrou cada trecho com zero tarefas pendentes na fila, enquanto o atraso ecológico chegou a três dias. O maior p99 ambiental por trecho foi 5,23 ms e o maior pico foi 10,56 ms. A fila da agenda e o atraso dos dias ecológicos são métricas distintas. O orçamento de 2 ms continua acima do alvo nos piores quadros.

## Critérios da etapa 16

O gate ecológico permanece bloqueado pelo balanço volumétrico global, pela recuperação de diversidade em redes conectadas e pelo custo dos piores quadros durante a exploração. A aprovação visual da etapa 15B pode ser avaliada separadamente no mesmo save.
