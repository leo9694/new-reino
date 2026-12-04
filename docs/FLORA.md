# Procedural Flora Engine

## Aparência e cobertura ao longo das estações

A projeção da flora viva preserva entre 77% e 88% dos candidatos nativos em categorias como árvores, flores, arbustos, cactos e grama. Esses percentuais são pisos da seleção determinística por categoria, antes de LOD e culling. O restante responde às coortes vivas. Cada candidato já pertence ao habitat daquela posição e a cobertura nativa é suprimida nas células inundadas. A visualização isolada de experimentos continua mostrando as coortes sem esse piso. Os registros de população e o catálogo mantêm suas identidades.

O clima ainda influencia germinação, crescimento, sementes e sobrevivência. A reprodução comum desacelera fora do pico fértil, e a pressão térmica excepcional continua afetando a sobrevivência. O florescimento, os frutos e os pigmentos dos exemplares próximos seguem o genoma. A cor das copas, da grama, das flores e dos cactos usa os mesmos materiais do jogo, com intensidades diferentes por tecido. A primavera realça verdes, o outono introduz dourados, o inverno puxa a folhagem para tons frios e a seca dá um tom mais palha.

No teste controlado, ao reduzir uma coorte de árvores de 1,4 para 0,2 adultos esperados, a seleção nativa passou de 95,4% para 88,1%. O ensaio também confirmou 84% para flores nativas mesmo sem uma coorte de flores na célula seca, e zero árvores na célula inundada. Os valores são probabilidades da regra determinística, com contagens discretas no terreno.

O comparativo mantém a câmera, o horário e a umidade e altera só o ponto do ano usado pelos pigmentos. A primavera e o verão estão acima. O outono e o inverno estão abaixo. O contador da cena registrou as mesmas 16.392 instâncias em todas as capturas, incluindo a vegetação e outros elementos instanciados. [Quatro estações na mesma câmera](screenshots/flora_ciclo_sazonal.png)

`Testar.ps1 -Rapido -Grafico` passou sem falhas. Em `Medir.ps1 -Perfil Leve -Ceu`, a 720p na Intel UHD, a vista fixa da floresta passou de 93,96 a 100,97 FPS. A travessia passou de 94,68 a 83,51 FPS, com p99 de 18,64 a 29,13 ms e RAM de pico de 465,4 a 466,7 MiB. Outra instância do jogo estava aberta. A repetição atingiu o limite de 60 s preparando a primeira janela de chunks. Os números registram as condições observadas e não isolam o custo da paleta.

Na estabilização, a dispersão ganhou persistência em células descarregadas. Os registros anteriores continuam legíveis. O ensaio prolongado conserva cinco seeds e 45 cenários até 100 anos. Os cenários Normal e Deserto com rio seguem até 1.000 anos com coortes agregadas. [Resultados](WORLD_STABILITY_REPORT.md)

## Flora contínua no mundo

O mundo finito preserva as 200 espécies e identifica a flora salva por WorldID. Novos representantes exigem um evento de germinação da própria espécie. A idade do representante começa nesse dia. As cópias salvas antes desse campo continuam legíveis e voltam a registrar novas germinações ao avançar. [Fundação ambiental](WORLD_FOUNDATION.md)

O relógio global avança com a física e funciona com o laboratório fechado. Um dia dura 30 minutos reais em velocidade normal. Em **F1 → Tempo**, é possível pausar, ajustar o calendário e a velocidade, avançar horas ou dias com confirmação e acompanhar a ecologia da célula atual. O HUD mostra a data e a hora. Uma única luz solar comanda a cor do céu, das nuvens, da água, do horizonte e da luz ambiente. O relógio é salvo por seed e geografia. O tempo entre sessões fica congelado.

Ao caminhar, o mundo simula nove células próximas com passos diários e até 40 intermediárias com passos semanais. Cada célula mede 32 m de lado. O raio padrão cobre 224 × 224 m. Células já visitadas logo além dele usam passos mensais enquanto estiverem em cache. O cache comporta até 81 células. As demais guardam em disco populações, estágios, água no solo, biomassa, banco de sementes, eventos e dia processado. Ao retornar, a fila recupera o atraso com passos de até 30 dias e, para atrasos superiores a dois anos, de até 90 dias. O trabalho é repartido em fatias com orçamento de 1 ms para iniciar novas operações.

A projeção por categoria reaproveita os MultiMeshes existentes. Perto do jogador, até nove representantes usam a anatomia e os materiais genéticos de suas espécies em novas posições verificadas no relevo. A célula salva a espécie e o dia de nascimento desse representante. A idade cronológica, o vigor e a água no solo influenciam a aparência. A escala é interpolada e as malhas são trocadas por estágio. Em **Tempo → Acompanhar planta selecionada**, um marcador mostra o vigor da planta próxima. **F1 → Flora** preserva a experiência manual e seu arquivo separado. **Voltar à flora do mundo** fecha a projeção experimental.

Os recursos biológicos podem ser consultados e consumidos em quantidades limitadas por célula. O consumo reduz biomassa, sementes ou matéria orgânica, conforme o recurso. A regeneração segue a ecologia. A água disponível usa a precipitação, a evaporação e os dados de profundidade e margem da hidrologia, sem retirar volume dos rios ou lagos.

As células distantes usam o mesmo modelo agregado com passos maiores, portanto a sequência de dispersão e o resultado podem diferir de uma visita com atualização diária. A dispersão alcança células vizinhas já carregadas. As condições hídricas atuais aproximam o intervalo ausente, sem histórico climático completo. O resto da população é acompanhado por grupos, e os representantes selecionados dependem de um ponto terrestre válido. As espécies aquáticas existem no modelo populacional e ainda não têm representantes vivos próprios no cenário. A regeneração de plantas pequenas aparece principalmente nos agrupamentos. O estado inicial e as regras do laboratório continuam disponíveis para comparação. O relógio comporta até 365 mil dias lógicos.

[Floresta ao meio-dia](screenshots/flora_continua_dia.png) · [Mesma câmera à meia-noite](screenshots/flora_continua_noite.png) · [Após 120 dias](screenshots/flora_continua_120_dias.png)

### Verificação da flora contínua

O teste do mundo descarrega e recupera a mesma célula com sua população e identidade do representante intactas. Também exercita consumo de recursos limitado ao estoque, crescimento em posição estável e a atualização de nove células por 1, 10 e 100 anos em cinco seeds. A suíte do laboratório mantém 45 cenários controlados nesses mesmos horizontes. O teste gráfico verifica a independência do F1 e a confirmação antes de avançar o relógio global.

Na captura da seed 28491, a floresta chegou ao dia 120 com 49 células carregadas e cinco novos representantes visíveis. O quadro ao meio-dia registra a mudança de cobertura e a meia-noite mantém o relevo legível em tons frios. Com a câmera parada ao fim do avanço, a medição de quatro segundos marcou 120,17 FPS, média de 8,32 ms, p95 de 9,26 ms e p99 de 9,93 ms. A última fatia de ecologia consumiu 0,037 ms. O avanço de 120 dias chegou a uma fatia de 2,777 ms. O orçamento de 1 ms controla o início de cada operação e uma operação já iniciada pode ultrapassá-lo.

### Desempenho da flora contínua

Comparação de `Medir.ps1 -Perfil Leve -Ceu` entre `c8db412` e a revisão com flora contínua. Godot 4.7.2 Standard, Compatibility OpenGL 3.3, driver Intel 32.0.101.7088, Windows 11, Core i5-1235U, Intel UHD e 16 GB de RAM. Janela e resolução interna em 1280 × 720, seed 28491, raio de três chunks e sombras ativas. O roteiro espera a estabilização de três vistas e atravessa 128 m da floresta ao deserto. Cada versão usa uma passagem em velocidade normal.

| Vista | FPS antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 118,72 → 119,70 | 8,42 → 8,35 | 10,23 → 9,17 | 14,29 → 9,59 |
| Deserto | 120,17 → 119,20 | 8,32 → 8,39 | 9,44 → 9,31 | 11,64 → 11,82 |
| Transição | 118,45 → 119,96 | 8,44 → 8,34 | 9,81 → 9,08 | 14,02 → 9,91 |
| Travessia | 106,12 → 108,94 | 9,42 → 9,18 | 14,81 → 15,06 | 19,34 → 19,24 |

A RAM residente de pico passou de 431,4 para 444,0 MiB. O tempo médio de geração e publicação dos 98 chunks passou de 129,42 para 119,34 ms. O maior quadro na travessia subiu de 41,78 para 72,54 ms. O personagem teve colisão disponível nas 76 amostras de cada versão. As medições descrevem esse trajeto e podem variar com a carga do sistema.

## Laboratório isolado

Na seed atual, abra **F1 → Flora** para consultar o catálogo por bioma, família e raridade. O laboratório amostra uma área de 3 × 3 células perto do jogador. **Rodar** ativa o relógio do experimento. Os botões avançam um dia, um mês de 30 dias ou um ano de 365 dias. Selecione seca ou chuva intensa para ver o efeito sobre o solo, a população e a biomassa. Restaurar cria uma nova amostra local. **Ir até a espécie selecionada** move o explorador para o centro da célula mais próxima onde exista uma população simulada da espécie. Quando a espécie está ausente na amostra, a busca verifica outros habitats usando a seed, o relevo, o clima e a hidrologia. A busca prioriza células com população inicial prevista e, na falta delas, visita um habitat adequado para exibir um exemplar de inspeção. A câmera enquadra o exemplar do genoma selecionado, com contorno vermelho. O exemplar é temporário, separado dos lotes de vegetação e do estado ecológico persistente. [Contorno no mundo](screenshots/flora_contorno.png)

## Modelo

Na aba **Flora**, os botões de tempo avançam a amostra ecológica. Junto ao relógio, o laboratório mostra o dia atual, o dia de destino e as mudanças em população esperada, biomassa e água na célula central desde o início do avanço. Avançar o tempo ou carregar um experimento também atualiza a vegetação visível nas nove células amostradas, uma área de 96 × 96 m. **Amostrar área atual / restaurar** recupera os lotes originais. Na comparação 3D, o controle **Idade relativa** mostra as mudanças no exemplar.

- O catálogo gera 100 espécies por bioma. As quantidades por tipo funcional são configuráveis no construtor. As cotas padrão de raridade são 40 comuns, 30 incomuns, 20 raras, 8 épicas e 2 lendárias por bioma. Identidade, genoma e eventos usam a versão `FLORA_VERSION`.
- A formação inicial sorteia populações maduras, jovens e envelhecidas onde há suporte. Raridade estreita as faixas ambientais e reduz a extensão regional do habitat inicial. A reprodução posterior depende da adequação e dos recursos locais.
- As células de 32 m amostram altitude, inclinação, temperatura, aridez e umidade no mundo existente. A hidrologia fornece profundidade nominal e influência de margem no centro da célula. Água, fertilidade, nutrientes, matéria orgânica, sombra e espaço são índices de 0 a 1. A água do solo chega a um máximo definido pela retenção. O experimento não retira vazão nem volume da simulação hídrica.
- A adequação combina água, luz, temperatura, solo, altitude, inclinação, aridez e espaço. Espécies aquáticas exigem água rasa. Espécies terrestres exigem solo fora da área inundada. Algumas atravessam a transição entre biomas conforme sua tolerância.
- O módulo de ciclo individual cobre semente, germinação, jovem, adulta, envelhecida, morta e decomposição. A simulação populacional guarda coortes de sementes, jovens, adultos e velhos. As quantidades fracionárias representam indivíduos esperados. A biomassa usa unidades relativas. O laboratório mostra o resultado agregado.
- Biomassa reduz espaço, luz e recursos disponíveis. Mortalidade adiciona matéria orgânica. Em clareiras, pioneiras aproveitam o espaço aberto e espécies que dependem de solo estruturado melhoram as chances com o acúmulo de matéria orgânica.
- Dispersão usa eventos determinísticos por célula, espécie e instante lógico. Vento, água, queda, propagação rasteira e vegetativa diferem na fração que se espalha para células adjacentes. A direção é sorteada, inclusive no caso da água. A ligação entre a direção da dispersão aquática e o fluxo do rio fica para a integração regional.

## Verificação

```powershell
. ./tools/Godot.ps1
& $GodotConsole --headless --path . --script res://tests/test_flora.gd
./Testar.ps1 -Grafico
./Medir.ps1 -Perfil Leve
```

A suíte final passou em 59,19 s, com 12,52 s no teste da flora e zero falhas. O teste gráfico abriu a aba, confirmou as 200 espécies e avançou o relógio um dia. O simulador testa cinco seeds em nove cenários por 1, 10 e 100 anos. O roteiro usa passos de 7 dias até o primeiro ano e 30 dias nos horizontes seguintes. A ordem inversa de inserção de células também foi testada. Valores médios por quadrícula de teste ao fim de 100 anos.

| Cenário | Indivíduos esperados | Espécies presentes | Biomassa |
| --- | ---: | ---: | ---: |
| Normal | 23,7 | 4,4 | 26,61 |
| Seca | 27,5 | 1,4 | 17,21 |
| Excesso de água | 29,0 | 4,0 | 21,06 |
| Solo pobre | 0,0 | 0,0 | 0,00 |
| Competição | 35,4 | 2,8 | 27,37 |
| Clareira | 20,8 | 3,8 | 26,59 |
| Margem de rio | 27,3 | 4,0 | 21,05 |
| Deserto isolado | 8,4 | 2,2 | 8,52 |
| Deserto com rio | 5,4 | 3,0 | 6,85 |

A seca favoreceu algumas espécies resistentes, com menor diversidade e biomassa apesar do número maior de indivíduos. O cenário de solo pobre extinguiu as populações locais. A suíte preserva esses resultados como casos de calibração. A amostra da hidrologia real usa a região do lago da seed 28491. Os testes de 100 anos usam perfis ambientais controlados para isolar as causas.

## Limites da primeira entrega

O experimento dura enquanto a cena está aberta. Ao restaurar a amostra ou mudar a configuração do mundo, ele reinicia. O fluxo ecológico ainda não altera instâncias visíveis e não roda em regiões descarregadas. Persistência do mundo, conversões de LOD ecológico, geometria por genoma e estágio, mapas botânicos e ligação bidirecional com a hidrologia pertencem aos marcos seguintes.

## Benchmark gráfico da primeira entrega

Godot 4.7.2 Standard, Compatibility, Intel UHD OpenGL 3.3, perfil Leve a 1280 × 720, seed 28491, raio dois e sombras ativas. A base em Git é `59ed261`. O benchmark mede a exploração padrão, com a aba Flora fechada. Ele mede o custo da integração da interface em repouso.

| Vista | FPS antes → depois | p99 antes → depois (ms) |
| --- | ---: | ---: |
| Floresta | 118,24 → 120,22 | 14,96 → 9,39 |
| Deserto | 119,06 → 116,44 | 12,58 → 16,92 |
| Transição | 119,68 → 120,21 | 10,27 → 9,41 |
| Travessia de 128 m | 119,35 → 118,95 | 11,33 → 13,10 |

A travessia manteve colisão nas 76 amostras. O tempo médio de quadro na travessia passou de 8,38 para 8,41 ms. O pico residente passou de 384,4 para 386,7 MiB. A geração média dos 60 chunks, incluindo a espera de publicação, passou de 77,67 para 56,14 ms em uma única medição por versão. Esses números não medem uma futura população ativa em todo o mundo. O experimento limita novas etapas diárias a uma janela de processamento de 1.200 µs por frame. Uma etapa já iniciada conclui antes da troca de frame.

## Flora Engine 2.0

A auditoria encontrou árvores reduzidas a cinco malhas, flores a três variantes e várias famílias baixas compartilhando o mesmo construtor. A revisão separa o DNA visual e conserva a seed ecológica, os IDs, os 100 genomas por bioma e a distribuição das classes de raridade.

Em **F1 → Flora → Comparação botânica 3D**, escolha uma espécie, fixe-a à esquerda e selecione outra. Os modos **Silhuetas** e **Anterior e atual** mostram mudanças estruturais sob a mesma projeção e luz. A comparação legada reaproveita os modelos-base antigos e uma aparência neutra com cores de vértice. Os controles expõem idade, saúde, estresse, flores, frutos e morte. A lista de tecidos exibe máscaras geradas, paleta, LOD, triângulos, memória estimada e medição de preparo. O botão de viagem enquadra a versão nova do genoma selecionado.

### Anatomia, material e ciclo

As 34 arquiteturas incluem perfis verticais, pendentes e expansivos, ramificação em filotaxia, rosetas, folhas compostas, espigas e flores radiais, assimétricas ou tubulares. O laboratório usa a mesma escala física dos pares. UVs de folhas e pétalas acompanham a geometria; tecidos volumétricos usam projeção local. Casca, musgo, folhas, pétalas e tecidos suculentos têm funções matemáticas distintas. Máscaras de 64² ou 128² com mipmaps são geradas por espécie e tecido, sem regenerar textura ao trocar idade ou saúde.

A validação da seed 28491 gerou as 200 geometrias em detalhe alto e baixo, verificou os triângulos e os UVs e obteve 200 assinaturas distintas de geometria normalizada e 200 máscaras distintas no primeiro tecido de cada espécie. A métrica de redundância usa forma, proporção, troncos, ramificação, folhas e flores. O teste reportou zero pares acima de 0,94, com 782 triângulos médios e pico de 4.445.

Na revisão visual, a árvore colunar passou a ser legível pela ramificação e pelas massas verticais. Os pares de flores, ervas e cactos distinguem padrões de crescimento e proporções. Algumas folhagens ainda exibem facetas de propósito no detalhe baixo. As capturas da seed 28491 mostram o [par antes e depois](screenshots/flora_2_comparativo.png), a [prancha de dez famílias](screenshots/flora_2_familias.png) e o [exemplar visitado com contorno vermelho](screenshots/flora_2_mundo.png).

### Abundância e persistência experimental

O controle de abundância aumenta o potencial de recrutamento de cada tipo funcional conforme a água, a fertilidade e o espaço. Os multiplicadores não injetam plantas e a fundação regional por raridade não muda. O mapa de nove células mostra cobertura, água, nutrientes por proxy de fertilidade, competição, população da espécie e adequação. Salvar e carregar guarda os estados de solo e das coortes, com versão e identificação da seed e da configuração geográfica. Os passos semanais e mensais aproximam os resultados diários quando o tempo é acelerado. A retomada em modo igual é determinística.

O laboratório projeta as coortes no mundo com uma vista local e reversível. A quantidade de plantas vivas determina quais posições procedurais continuam visíveis, a proporção de jovens e velhas define a escala e a água disponível modula a cor. A projeção reaproveita os MultiMesh de cada categoria, respeita os controles de densidade e LOD e usa os apoios originais do terreno. O modelo continua agregado por espécie e célula. A vista representa famílias por meio das malhas compartilhadas do cenário. A persistência dessa área usa o salvamento do laboratório. A ecologia do restante do mundo e a persistência de indivíduos continuam pendentes.

Com a câmera fixa na floresta baixa (seed 28491, chunk `(-2, 0)`), as instâncias ativas passaram de 9.800 no dia 1 para 8.522 no dia 3.650, com chuva normal e passo semanal. Na mesma vista, a projeção estabilizada registrou 116,61 FPS, quadro médio de 8,58 ms, p95 de 12,12 ms e p99 de 17,08 ms durante quatro segundos. Condições de captura: perfil Leve, 1280 × 720, Godot 4.7.2 Compatibility, Intel UHD OpenGL 3.3 (32.0.101.7088), Intel Core i5-1235U, Windows 11. [Dia 1](screenshots/flora_tempo_antes.png) · [Dia 3.650](screenshots/flora_tempo_depois.png)

Na travessia padrão de 128 m com o laboratório fechado, `Medir.ps1 -Perfil Leve -Ceu` registrou 117,28 FPS, p95 de 11,74 ms, p99 de 14,47 ms, pico residente de 394,9 MiB e geração média de 121,74 ms para 60 chunks. Houve colisão nas 76 amostras. A suíte `Testar.ps1 -Grafico` passou em 142,59 s, incluindo teste de avanço, carga e restauração dos MultiMesh.

### Benchmark da revisão botânica

Base Git `7b67451`. Godot 4.7.2 Standard em Compatibility, Windows 11, Intel Core i5-1235U, Intel UHD OpenGL 3.3 (32.0.101.7088), 16 GB de RAM. O roteiro `Medir.ps1 -Perfil Leve` usou 1280 × 720, seed 28491, raio dois e sombras ativas. A câmera visitou as mesmas posições em floresta, deserto e transição, seguida da travessia de 128 m. O laboratório permaneceu fechado.

| Vista | FPS antes → depois | Quadro médio antes → depois (ms) | p95 antes → depois (ms) | p99 antes → depois (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 119,74 → 119,21 | 8,35 → 8,39 | 9,36 → 9,22 | 10,20 → 13,82 |
| Deserto | 119,95 → 120,22 | 8,34 → 8,32 | 9,51 → 9,04 | 9,82 → 9,41 |
| Transição | 120,24 → 119,21 | 8,32 → 8,39 | 8,95 → 9,32 | 9,46 → 10,48 |
| Travessia | 119,54 → 120,01 | 8,37 → 8,33 | 9,58 → 9,11 | 10,57 → 9,64 |

Na travessia, houve colisão nas 76 amostras. As chamadas de desenho mantiveram média de 102,4, as primitivas passaram de 93.400 para 93.519 e as instâncias permaneceram em 8.952. O pico residente subiu de 385,5 para 404,8 MiB. A geração média dos 60 chunks, incluindo espera de publicação, foi de 78,32 para 56,89 ms. Cada número representa uma passagem por versão. A carga de populações botânicas em todos os chunks ainda precisa de uma medição própria.

A suíte gráfica e headless passou em 69,71 s, com 45 cenários ecológicos em cinco seeds. Em execução headless separada, o preparo médio das 200 malhas adultas foi de 3,21 ms. Em uma espécie de cada arquitetura, a geração CPU do conjunto de tecidos levou 105,20 ms em 128² e 26,32 ms em 64², sem incluir upload. O cache mantém até oito conjuntos de texturas e 18 malhas, com até quatro pedidos pendentes e um preparo ativo. O consumo de VRAM não foi medido separadamente.

### Flores silvestres no mundo

O streaming usa cinco formas de flores, com pétalas arredondadas, estrelas, campânulas, taças e margaridas. Pétalas, miolos e folhas recebem cores próprias na malha procedural. Os três LODs reutilizam as malhas em lotes MultiMesh.

Clareiras iluminadas recebem grupos suplementares em posições amostradas numa sequência exclusiva de flores. Cada posição é verificada contra o relevo, a trilha e a inundação. Na seed 28491, os mesmos 25 chunks da floresta passaram de 701 para 1.129 grupos de flores (+61,1%). Os buffers de instâncias das demais categorias produziram a mesma assinatura. [Antes](screenshots/flores_antes.png) · [Depois](screenshots/flores_depois.png)

Benchmark contra `49a042e` em Godot 4.7.2 Compatibility, Windows 11, Intel Core i5-1235U, Intel UHD OpenGL 3.3 (32.0.101.7088), 16 GB de RAM. Perfil Leve em 1280 × 720, seed 28491, raio dois e sombras ativas.

| Vista | FPS antes → depois | Quadro médio antes → depois (ms) | p95 antes → depois (ms) | p99 antes → depois (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 109,45 → 115,94 | 9,14 → 8,62 | 16,16 → 9,53 | 17,17 → 16,74 |
| Deserto | 119,97 → 119,46 | 8,34 → 8,37 | 9,01 → 9,17 | 9,40 → 9,71 |
| Transição | 116,31 → 116,99 | 8,60 → 8,55 | 9,91 → 9,23 | 16,65 → 16,53 |
| Travessia de 128 m | 118,41 → 114,74 | 8,44 → 8,72 | 9,24 → 10,97 | 15,95 → 16,68 |

Na floresta, as chamadas de desenho passaram de 111 para 113 e as primitivas de 132.977 para 140.379. A RAM residente de pico passou de 397,1 para 395,9 MiB e a geração média dos 60 chunks de 73,97 para 110,23 ms. A travessia manteve colisão nas 76 amostras, com um pico de quadro de 44,88 ms contra 17,22 ms na base. Duas medições da revisão atingiram o limite inicial de espera do streaming. A medição concluída usou `-Ceu`, que, sem captura, ampliou a espera de 14 para 24 s e manteve as vistas medidas. Havia outra janela do jogo aberta durante essa última execução. A suíte `Testar.ps1 -Grafico` passou em 100,24 s.
