# Hidrologia procedural

Na estabilização, os lagos passaram a persistir uma recarga de base por região. A chuva regional dirige o escoamento e a recarga em escalas de tempo distintas. Uma bacia tem a mesma evolução quando o observador passa de uma região seca para uma chuvosa. O formato anterior das bacias continua legível, com recarga inicial de 0,88 para registros antigos. [Testes](WORLD_STABILITY_REPORT.md)

O núcleo consulta a superfície original em regiões de 1.024 m. A grade padrão tem 128 × 128 células, a 8 m de espaçamento. O Priority-Flood começa num portal escolhido pela rede regional ou no fundo de uma bacia terminal. Um segundo passe escolhe a maior descida D8 sempre que possível. Em áreas planas, a ordem da fila resolve o empate sem ciclos. A acumulação percorre a ordem inversa e mantém cotas originais separadas das cotas de roteamento. [Barnes, Lehman e Mulla sobre Priority-Flood](https://arxiv.org/abs/1511.04463)

Cada região pode drenar para um vizinho cardinal de menor altitude média. Um portal é escolhido de forma determinística ao longo da aresta e sua cota, largura e vazão nominal são compartilhadas pelas duas regiões. Quando duas saídas consecutivas subiriam, a primeira conexão é descartada e a região torna-se terminal. As demais arestas são fechadas. Isso limita o cálculo ao entorno, com vazão de contorno aproximada, e evita depender da ordem de carregamento. O cache publicado na thread principal retém até 12 regiões e um trabalhador gera uma por vez.

Células afundadas com nível de enchimento aproximadamente igual formam depressões locais. A soma das profundidades fornece a capacidade no vertedouro. Depressões extensas, de borda ou com pouca alimentação no deserto permanecem fora da representação gráfica inicial. A grade representa bacias e portais em resolução regional, com a direção de fluxo separada das malhas dos chunks.

## Terreno e água

Os canais começam quando a área de contribuição passa de 5.504 m². O peso da chuva diminui no deserto, e o escoamento acumulado perde uma fração maior por célula. A largura e a profundidade crescem com a vazão nominal. A velocidade usa uma aproximação de Manning com seção retangular. As cotas de entrada e saída são ordenadas no sentido da corrente e os pontos interiores se aproximam da média dos vizinhos para suavizar as curvas.

O leito é escavado antes da geração da malha final e da colisão. O corte arredonda o talude e tem limite de oito metros. As bordas dos chunks e o primeiro anel do horizonte usam a mesma amostragem do canal. A malha de água é cortada contra a grade de terreno, usa superfície horizontal nas áreas de lago e mantém a geometria pronta para reativar leitos secos. Os detalhes da água diminuem com a distância.

Chuva, infiltração e evaporação são expressas em m³/s, área em m², volume em m³ e tempo em segundos simulados. Os lagos têm um balanço próprio, com transbordamento transferido às bacias seguintes quando a conexão está presente no grafo local. A simulação avança em passos de 900 s simulados por padrão. Uma aproximação de volume versus cota move a superfície de cada lago usando parâmetros por instância, sem reconstruir a malha. [Parâmetros por instância na Godot 4.7](https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/shading_language.html)

O gerador de materiais produz um mapa periódico de 64 × 64 em memória. O shader opaco mistura água rasa, profunda, fluvial, lacustre e espuma. As pinceladas seguem a direção local da corrente, e os trechos íngremes usam animação vertical. Os pigmentos da margem variam entre solo úmido, lama, areia molhada e rocha molhada. A vegetação da floresta se concentra um pouco mais nas margens e evita os leitos classificados como inundados.

## Laboratório

Abra **F1 → Hidrologia** para ver a grade de acumulação ou direção D8, inspecionar vazão e profundidade e verificar o volume dos lagos. O painel ajusta chuva, evaporação e velocidade do tempo, inclui atalhos para estiagem e chuva, pausa a simulação e compara os materiais da água. Os botões de localização procuram o tipo escolhido na região atual e nas quatro vizinhas cardinais. O localizador posiciona a câmera em voo junto ao alvo.

## Limites

A rede de borda compartilha vazões nominais. O balanço dinâmico dos lagos usa o grafo de cada região em cache. Quando uma região sai do cache, uma visita posterior recria o relevo, a rede e o volume inicial procedurais. As conexões de depressões são simplificadas e a vazão dinâmica dos rios é modulada pelo clima, sem integração hidráulica bidirecional entre regiões. Trechos que exigiriam mais de oito metros de corte ficam secos para evitar abrir gargantas artificiais. As quedas são rampas íngremes com espuma procedural. A água termina no limite de renderização dos chunks ativos e o terreno distante permanece visível além deles.

## Capturas

- [Rio na transição](screenshots/hidrologia_rio.png)
- [Lago da floresta](screenshots/hidrologia_lago.png)
- [Cachoeira](screenshots/hidrologia_cachoeira.png)
- [Floresta](screenshots/hidrologia_floresta.png) · [deserto](screenshots/hidrologia_deserto.png) · [transição](screenshots/hidrologia_transicao.png)

## Desempenho

Medição em 01/12/2026 com Godot 4.7.2 Standard, Compatibility, Intel UHD e driver OpenGL 3.3 32.0.101.7088. Perfil Leve a 1280 × 720, raio dois, sombras ativas e seed 28491. A base é a revisão dos biomas `24d832b`, medida com o mesmo trajeto no comparativo de detalhe. Reproduza a revisão com `./Medir.ps1 -Perfil Leve -Hidrologia -Capturar`.

| Cena | FPS médio antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 120,06 → 120,08 | 8,33 → 8,33 | 8,80 → 9,15 | 9,00 → 9,61 |
| Deserto | 120,11 → 120,07 | 8,33 → 8,33 | 8,85 → 8,96 | 9,21 → 9,63 |
| Transição | 120,12 → 120,00 | 8,33 → 8,33 | 8,80 → 9,28 | 9,10 → 9,77 |
| Travessia de 128 m | 119,01 → 119,62 | 8,40 → 8,36 | 9,13 → 9,16 | 12,95 → 10,70 |

As 76 amostras da travessia mantiveram colisão. O pico de RAM residente foi de 370,4 para 398,9 MiB. A região de referência levou 393,83 ms em segundo plano e produziu 878 trechos, 20 bacias lacustres e quatro quedas. O passo hídrico medido com quatro regiões em cache levou 414 µs.

Na vista de rio, a água levou o total de 96 a 105 chamadas e acrescentou 2.535 primitivas. A CPU de renderização medida passou de 1,050 para 1,156 ms. A variação da GPU de 4,761 para 4,745 ms ficou dentro da dispersão das amostras. Lago e cachoeira renderizaram a 120,19 e 119,98 FPS médios no perfil Leve, respectivamente.

A suíte `./Testar.ps1 -Grafico` passou em 45,67 s. Os testes incluem cinco seeds, depressão sintética com vertedouro, níveis monotônicos, continuidade nos portais, reativação de um leito seco, conservação do balanço, limite do cache, costura da colisão e publicação da água no jogo.

A repetição com `./Medir.ps1 -Perfil Ultra -Hidrologia` usou 720p, raio um e sombras direcionais desativadas. Foram 120,01 FPS médios na travessia com p99 de 9,65 ms, 120,24 FPS na cachoeira e 120,22 FPS no lago. O pico residente foi de 376,2 MiB e o passo hídrico medido levou 488 µs com quatro regiões.

## Revisão das margens e costuras

A revisão 2 do perfil dos canais mantém a rede regional, os portais e a grade de terreno. Uma cota máxima segue o escoamento e evita que um ressalto a jusante eleve o canal a montante. O leito corta ressaltos de até oito metros e recompõe margens baixas localmente em até 0,65 m. Trechos fora desse limite ou suspensos sobre terreno fora de uma bacia são descartados antes da escavação.

Rios e lagos são recortados separadamente. Primeiro, a água é limitada ao leito ou à bacia. Em seguida, a linha da margem é calculada onde a superfície encontra o triângulo da malha de terreno. Lagos permanecem horizontais nas junções com rios, e sua retração usa a profundidade real em metros. Na borda de dois chunks, a altura e a profundidade são obtidas das mesmas coordenadas globais.

O teste de regressão cobre um canal em declive cruzando a borda entre chunks, a interseção exata de um lago com o terreno e um ressalto que precisa ser escavado para preservar a direção do escoamento.

A suíte completa com `./Testar.ps1 -Grafico` passou sem falhas em 53,84 s. Na seed 28491, a região de referência passou de 613 para 283 trechos nominalmente molhados com o fator de chuva inicial de 0,88. A redução vem da exclusão de superfícies suspensas e de trechos que ultrapassariam o corte máximo ou a direção de escoamento. A rede de drenagem calculada e os 20 lagos potenciais da região permanecem.

- Lago da floresta [antes](screenshots/hidrologia_lago.png) · [depois](screenshots/margens_lago.png)
- [Rio revisado](screenshots/margens_rio.png) · [queda revisada](screenshots/margens_cachoeira.png)
- [Floresta](screenshots/margens_floresta.png) · [deserto](screenshots/margens_deserto.png) · [transição](screenshots/margens_transicao.png)

A medição desta revisão usou Godot 4.7.2 Compatibility, Intel UHD, perfil Leve a 1280 × 720, raio dois e sombras ativas. Execute `./Medir.ps1 -Perfil Leve -Hidrologia -Capturar`. Os pontos fixos ficaram entre 118,45 e 120,16 FPS. A travessia de 128 m registrou 116,01 FPS médios, p95 de 9,79 ms e p99 de 16,72 ms, ante 119,62 FPS e p99 de 10,70 ms no marco anterior. Houve colisão nas 76 amostras. Pico residente de 381,0 MiB. A região levou 719,39 ms para ser gerada em segundo plano e o passo hídrico medido levou 711 µs com quatro regiões em cache. A medição foi realizada com outra janela do jogo aberta.

## Revisão do traçado pelos vales

O perfil hidráulico v3 refina a drenagem regional na grade de 2 m usada pela malha e pelo colisor. Para cada trecho, o gerador testa corredores laterais e compara a altitude, os ressaltos e o desvio do curso, em coordenadas globais. A rota escolhida usa arestas reais dos triângulos e estações com cotas não crescentes. O ajuste rejeita passagens que exigiriam mais de 5 m de diferença entre a superfície da água e o terreno das estações intermediárias, ou que ficariam suspensas sobre uma depressão. A escavação do leito admite a profundidade do canal além dessa diferença.

O chunk aguarda as regiões hidrográficas vizinhas antes de publicar terreno, colisão e água. Os três usam o mesmo traçado. A grade regional continua governando o escoamento, com os portais abertos apenas quando os dois lados têm conexão utilizável. Cabeceiras começam estreitas. Canais sem saída podem perder vazão em depressões locais, desde que tenham pelo menos 26 m de percurso conectado. A largura e a vazão recuam em direção ao ponto de infiltração.

Uma fração da chuva infiltrada alimenta a recarga subterrânea. O gerador libera parte dessa recarga em nascentes onde a forma do relevo, a área de contribuição e o clima favorecem a saída da água. A chuva rápida e a contribuição das nascentes seguem o fluxo e as perdas do modelo. A vazão subterrânea responde mais devagar à chuva e à estiagem. Em **F1 → Hidrologia**, os pontos claros do mapa indicam nascentes possíveis. O cálculo usa um balanço simplificado por bacia com evaporação e infiltração, atualizado em passos de tempo. A malha da água usa profundidade local, e a corrente desloca a textura em coordenadas globais.

O sistema prioriza canais apoiados no relevo. Em vales sem saída viável na resolução atual, o escoamento de superfície pode desaparecer por infiltração ou permanecer como drenagem sem uma faixa visível de água. A direção das bacias é aproximada na escala regional.

- [Rio recalculado](screenshots/vales_rio.png) · [queda](screenshots/vales_cachoeira.png) · [lago](screenshots/vales_lago.png)
- [Floresta](screenshots/vales_floresta.png) · [deserto](screenshots/vales_deserto.png) · [transição](screenshots/vales_transicao.png)

A suíte completa `./Testar.ps1 -Grafico` passou em 46,63 s. As regressões incluem cinco seeds, um vale curvo com leito molhado em todas as estações, rejeição de um barranco suspenso, uma nascente durante estiagem curta e a costura entre chunks.

Medição em 01/12/2026 com Godot 4.7.2 Compatibility, Intel UHD OpenGL 3.3, perfil Leve a 720p, raio dois, sombras ativas e seed 28491. Execute `./Medir.ps1 -Perfil Leve -Hidrologia -Capturar`. As câmeras da floresta, do deserto e da transição seguem o mesmo roteiro. As câmeras de rio e cachoeira escolhem trechos do traçado vigente, por isso o enquadramento pode mudar em relação às capturas anteriores.

| Cena | FPS médio anterior → atual | Quadro médio (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 118,45 → 106,74 | 8,44 → 9,37 | 16,03 → 18,52 |
| Deserto | 120,16 → 119,83 | 8,32 → 8,34 | 9,71 → 9,75 |
| Transição | 118,89 → 118,82 | 8,41 → 8,42 | 15,52 → 15,67 |
| Travessia de 128 m | 116,01 → 119,07 | 8,62 → 8,40 | 16,72 → 11,86 |

O pico residente foi de 380,3 MiB. As 76 amostras da travessia mantiveram colisão. A região de referência foi gerada em 585,36 ms em segundo plano, com 73 trechos registrados, 33 nascentes potenciais, 20 lagos e três quedas. A revisão anterior registrava 417 trechos nessa região. O passo hídrico levou 536 µs com quatro regiões em cache.

## Colunas de água, nível e transparência

A água usa colunas entre o leito e a superfície. A seção dos rios é um pouco mais funda em função da vazão. A malha guarda a espessura em metros, integra a capacidade geométrica por triângulo e fecha as bordas expostas até o fundo. A costura dos chunks compartilha a superfície, mantendo os limites internos abertos. Rio e lago dividem a área da confluência por um recorte comum. [Atributos de malha na Godot 4.7](https://docs.godotengine.org/en/4.7/classes/class_arraymesh.html)

O nível dos rios responde à vazão com a aproximação h proporcional a Q elevado a 3/5, derivada de Manning para um canal largo. A resposta do escoamento à chuva é gradual e a recarga das nascentes mantém seu intervalo mais lento. O nível fica limitado pela capacidade previamente gerada do leito. Os lagos seguem o balanço de armazenamento e a curva de volume do sistema hidrográfico. Em **F1 → Hidrologia**, o painel exibe o escoamento e a profundidade estimada para a vazão atual.

A luz perde intensidade conforme atravessa uma coluna mais espessa. Nos rasos, a transparência deixa ver o fundo. Em profundidade, a água absorve mais luz. A superfície reflete mais perto do horizonte, e a corrente desloca marcas e ondas curtas em coordenadas globais. O material usa uma textura procedural compartilhada e transparência simples. A representação do escoamento é por colunas em cada seção do leito.

- [Água rente à margem](screenshots/volume_margem.png) · [rio e confluência](screenshots/volume_rio.png)
- [Lago](screenshots/volume_lago.png) · [vista submersa](screenshots/volume_submerso.png) · [queda](screenshots/volume_cachoeira.png)
- [Floresta](screenshots/volume_floresta.png) · [deserto](screenshots/volume_deserto.png) · [transição](screenshots/volume_transicao.png)

A câmera livre consulta as mesmas faces recortadas que formam a superfície. Ao cruzar o nível da água, vê a face inferior e a visibilidade diminui gradualmente com a distância. O sombreado submerso usa neblina por distância da câmera e uma faixa de tolerância junto à superfície para que o ambiente não pisque com pequenas oscilações. A consulta se limita à célula da câmera no chunk carregado.

A suíte completa `./Testar.ps1 -Grafico` passou em 66,85 s. Os testes cobrem volume conhecido, posição do fundo, continuidade entre chunks, partição da junção entre rio e lago, profundidade dentro e fora do volume, chuva gradual e pausa da simulação.

Medição em 01/12/2026 com Godot 4.7.2 Standard, Compatibility, Intel UHD OpenGL 3.3, perfil Leve a 1280 × 720, raio dois, sombras ativas e seed 28491. A referência é a revisão `b1728e2`. Execute `./Medir.ps1 -Perfil Leve -Hidrologia -Capturar`. As três primeiras cenas usam as mesmas posições. As vistas de água são posicionadas em relação aos níveis simulados de cada revisão.

| Cena | FPS médio anterior → atual | Quadro médio (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 106,74 → 119,28 | 9,37 → 8,38 | 18,52 → 12,55 |
| Deserto | 119,83 → 119,06 | 8,34 → 8,40 | 9,75 → 13,31 |
| Transição | 118,82 → 119,69 | 8,42 → 8,36 | 15,67 → 9,62 |
| Travessia de 128 m | 119,07 → 116,88 | 8,40 → 8,56 | 11,86 → 16,03 |

O pior quadro da travessia levou 29,17 ms. Houve colisão nas 76 amostras. A região de referência levou 686,54 ms para ser gerada em segundo plano e o passo hídrico medido levou 1.262 µs com quatro regiões no cache. O pico de RAM residente foi de 376,1 MiB, ante 380,3 MiB.

Na vista do rio, a água acrescentou cinco chamadas de desenho e 2.944 primitivas. O tempo médio de quadro foi de 8,34 ms com a água oculta e 8,38 ms com a água visível. As vistas da cachoeira e do lago registraram 117,86 e 118,85 FPS médios.

## Margens assentadas e auditoria automática

O limite matemático de um canal ou de uma bacia podia terminar antes que a superfície tocasse a encosta. A malha anterior fechava o volume com uma face vertical nesse ponto. Agora a coluna perde profundidade perto desse limite e termina no triângulo real do leito. A cota nominal continua no interior onde há margem suficiente. A transparência acompanha a espessura nos últimos centímetros, inclusive na vista submersa. A revisão 2 da seção também amplia discretamente o alcance das bacias para que o relevo fino defina a margem em mais pontos. O ajuste preserva o relevo, a drenagem regional e as seeds.

Quando rio e lago compartilham um triângulo do terreno, o recorte usa o limite superior das profundidades permitidas. A troca de origem acontece onde as superfícies nominais se encontram na mesma cota. Nessa pequena faixa, a animação e as diferenças de nível se atenuam até a cota comum, e voltam gradualmente longe do contato. Isso preserva a junção visível enquanto cada lado responde à vazão e ao armazenamento. A auditoria geométrica verifica a seção nominal, e o teste de regressão da junção confirma a atenuação nos contatos molhados.

A auditoria faz parte de `Testar.ps1` e não usa janela gráfica. Para executá-la sozinha, use `./Testar.ps1 -Hidrologia`. Para reproduzir um ponto específico, use `./Testar.ps1 -Hidrologia -Seed 28491 -Chunk '-6,3'`. Os alertas fornecem seed, chunk, posição global XZ e causa. O processo devolve um código de falha se encontrar alguma violação.

- Na grade de produção, verifica se o caminho D8 chega a uma célula vizinha a jusante, sem ciclos, subidas nem vazão inválida. Também verifica o perfil dos canais.
- Em seca, chuva forte e chuva normal, verifica a capacidade e a conservação de massa dos lagos, incluindo evaporação, infiltração e transbordamento.
- Nas malhas, reconstrói o triângulo do leito para conferir cada coluna. Busca faces verticais, margens suspensas e degraus entre superfícies e compara a altura e a profundidade em pares de chunks a cada 25 cm ao longo da costura.

A auditoria anterior à correção reproduziu faces verticais na seed 28491, no chunk (-6, 3), perto de XZ (-373, 204). Foram 2.892 alertas ao usar o gerador anterior. Uma única face pode provocar vários alertas. A revisão passou por 37 chunks, 13.428 faces, 10.467 bordas e 492 passos de lago em duas seeds, sem falhas. O teste direcionado ao chunk (-6, 3) passou em 1,25 s. A auditoria nas duas seeds levou 4,76 s e a suíte completa com `./Testar.ps1 -Grafico` passou em 54,38 s.

- Margem baixa [antes](screenshots/volume_margem.png) · [depois](screenshots/margens_assentadas_margem.png)
- Confluência [antes](screenshots/volume_rio.png) · [depois](screenshots/margens_assentadas_rio.png)
- [Cachoeira](screenshots/margens_assentadas_cachoeira.png) · [vista submersa](screenshots/margens_assentadas_submerso.png)

Medição em 01/12/2026 com Godot 4.7.2 Standard, Compatibility, Intel UHD OpenGL 3.3, perfil Leve a 1280 × 720, raio dois, sombras ativas e seed 28491. O comparativo usa a revisão `a8969dd` e o roteiro `./Medir.ps1 -Perfil Leve -Hidrologia -Capturar`. Havia outra janela do jogo aberta.

| Cena | FPS médio anterior → atual | Quadro médio (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 119,28 → 107,42 | 8,38 → 9,31 | 12,55 → 19,60 |
| Deserto | 119,06 → 120,24 | 8,40 → 8,32 | 13,31 → 9,58 |
| Transição | 119,69 → 119,08 | 8,36 → 8,40 | 9,62 → 12,78 |
| Travessia de 128 m | 116,88 → 116,75 | 8,56 → 8,57 | 16,03 → 15,87 |
| Rio | 119,37 → 117,68 | 8,38 → 8,50 | 10,40 → 16,86 |

Na travessia, houve colisão nas 76 amostras e o pior quadro levou 30,34 ms. A região de referência ficou pronta em 627 ms em segundo plano, com 73 trechos, 20 lagos e três quedas. O passo hídrico medido levou 551 µs com quatro regiões no cache. O pico de RAM residente ficou em 395,1 MiB, ante 376,1 MiB.

## Superfície dos lagos profundos

A revisão 3 da seção hídrica preserva o plano de água no interior do lago, inclusive quando o fundo varia vários metros. A transição para o leito fica restrita à faixa externa da bacia. A inclinação dessa faixa acompanha a profundidade local, mantendo o recorte de profundidade e a junção com os rios. O balanço dos lagos e o relevo original permanecem iguais.

A auditoria agora mede a superfície a cada metro no interior das bacias quando a profundidade nominal é de pelo menos 2 m. Compara a cota gerada com a cota da bacia, com tolerância de 3,5 cm, e sinaliza trechos sem cobertura. Na junção, a superfície mais alta do rio ou de outra bacia pode ocupar o ponto. A auditoria usa a geometria nominal e as ondas continuam sendo aplicadas pelo material.

Na revisão anterior, a verificação inicial encontrou 1.037 pontos rebaixados. O defeito apareceu, por exemplo, na seed 28491, no chunk (-2, 12), perto de XZ (-125, 785). Reproduza com `./Testar.ps1 -Hidrologia -Seed 28491 -Chunk '-2,12'`. Após a correção, o teste direcionado passou em 331 pontos até 7,29 m de profundidade. A auditoria completa verificou 6.607 pontos até 8,93 m em 37 chunks sem falhas.

A suíte completa `./Testar.ps1 -Grafico` passou em 73,08 s. O benchmark `./Medir.ps1 -Perfil Leve -Hidrologia -Capturar` usou Godot 4.7.2 Compatibility e Intel UHD OpenGL 3.3, perfil Leve a 1280 × 720, raio dois, sombras ativas e seed 28491. A base é `c9a3235`, com o mesmo roteiro para as cenas comparadas.

| Cena | FPS médio anterior → atual | Quadro médio (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 107,42 → 116,25 | 9,31 → 8,60 | 19,60 → 16,12 |
| Deserto | 120,24 → 119,39 | 8,32 → 8,38 | 9,58 → 9,78 |
| Transição | 119,08 → 108,86 | 8,40 → 9,19 | 12,78 → 22,42 |
| Travessia de 128 m | 116,75 → 117,15 | 8,57 → 8,54 | 15,87 → 16,25 |
| Rio | 117,68 → 118,47 | 8,50 → 8,44 | 16,86 → 15,69 |

Na travessia houve colisão nas 76 amostras, com p95 de 9,33 ms e pior quadro de 44,04 ms. A região de referência foi gerada em 593,79 ms em segundo plano.

A vista do lago profundo registrou 117,89 FPS médios, com p99 de 16,23 ms. O pico de RAM residente foi de 376,4 MiB. A execução final de `./Testar.ps1 -Hidrologia` terminou em 5,13 s, com zero falhas. [Vista do trecho que reproduziu o erro](screenshots/lagos_planos_profundo.png) · [Vista de outro lago na floresta](screenshots/lagos_planos_lago.png)

## Vegetação terrestre e água

O gerador de natureza consulta os triângulos de água na posição exata da raiz, usando o índice da malha do chunk. A consulta usa a cota máxima modelada, então os leitos que voltam a encher seguem reservados durante a estiagem. A pintura do solo ainda usa a umidade das margens para as transições de cor.

A exclusão vale para toda a vegetação terrestre, incluindo os tufos de grama distribuídos ao redor de cada planta principal. As rochas e os marcos rochosos são distribuídos pelos critérios geológicos existentes, inclusive em áreas inundáveis. Os fluxos aleatórios de aparência foram preservados para que a exclusão de um tufo não altere os vizinhos.

A auditoria verifica as instâncias do gerador de chunks contra a malha da água. Ela encontrou 154 plantas em posições inundadas na revisão `db930f0`. Após a correção, a amostra inclui 4.623 plantas em terra e 27 rochas na água, com zero plantas em áreas inundadas. A auditoria levou 9,10 s e a suíte completa `./Testar.ps1 -Grafico` passou em 83,32 s.

Medição em 01/12/2026 com `./Medir.ps1 -Perfil Leve -Hidrologia`, Godot 4.7.2 Compatibility, Intel UHD OpenGL 3.3, 1280 × 720, raio dois, sombras ativas e seed 28491. Havia outra janela do jogo aberta. A travessia de 128 m registrou 117,28 FPS médios, p95 de 9,22 ms e p99 de 15,48 ms, com colisão nas 76 amostras. Na revisão `db930f0`, a travessia do mesmo roteiro registrou 117,15 FPS e p99 de 16,25 ms. O tempo médio de geração por chunk no roteiro passou de 146,32 para 148,84 ms. O pico de RAM residente foi de 375,6 MiB, ante 376,4 MiB. A vista de rio registrou 119,98 FPS e a de lago 119,44 FPS.

## Integração geográfica

Na cena principal, a hidrologia avança pelo **F1 → Tempo** em intervalos de 15 minutos lógicos. A precipitação e a evaporação continuam ajustáveis na aba **Hidrologia**. Os volumes lacustres são gravados por região e por WorldID. Ao revisitar uma região, o atraso hídrico usa a vazão, a evaporação e a infiltração atuais. Os portais regionais precedem a geração dos chunks. O litoral escoa para o nível do mar, com um oceano simplificado. [Validação e limites](WORLD_FOUNDATION.md)
