# Estabilização da fundação do mundo

## Marco A. Estado inicial

Checkpoint limpo `66915d9`, preservado pela tag `world-foundation-stabilization-base`. O roteiro inicial usa `Medir.ps1 -Perfil Leve -Ceu -Clima -Fundacao` em Godot 4.7.2, Compatibility, 1280 × 720. Cenas gráficas e testes headless usam instâncias isoladas de saves de jogadores.

| Etapa | Estado inicial e evidência disponível |
| --- | --- |
| 1. Geração e streaming | Existente. Testes de terreno, colisões, origem flutuante e carregamento finito. |
| 2. Renderização | Existente. Comparador Painterly, os dois biomas, sombras e testes gráficos. |
| 3. Materiais | Existente. Receitas procedurais, mipmaps, banco compartilhado e galeria. |
| 4. Água | Parcial. Lagos e rede foram testados. A escala do balanço interno e a influência da posição do explorador exigem auditoria. |
| 5. Flora e DNA | Existente. Catálogo de 200 espécies, testes de malhas, tecidos e coortes. |
| 6. Tempo | Existente. Calendário e relógio partilhado verificados em bancada. |
| 7. Flora contínua | Com problemas. Depósitos enviados a células descarregadas podem atingir o gravador antes de existir uma coorte residente. |
| 8. Geografia e saves | Existente. Identidades independentes, backup do estado da sessão e cena finita de referência. |
| 9. Agenda e desempenho | Experimental. Limite de início de tarefas, com excessos de orçamento e atraso de recuperação em saltos. |
| 10. Clima | Parcial. A grade e a continuidade são verificadas. A chuva pode abranger a maior parte das células e o balanço atmosférico usa unidades internas. |
| 11. Estações | Existente. Curvas sazonais e respostas por espécie foram testadas em bancada. |

O grafo operacional parte da geografia e do relógio e alimenta atmosfera → hidrologia → água disponível → população → representação. O clima também fornece temperatura, luz e vento diretamente à flora. O agendador controla a frequência e o WorldID isola a persistência. A atmosfera recebe umidade terrestre parametrizada. A cobertura ecológica ainda não fecha um balanço físico de evapotranspiração.

## Gate quantitativo

- Nenhum erro de execução na suíte e nenhum P0/P1 bloqueador confirmado em aberto.
- Estado reproduzível com a mesma seed, sequência lógica e modo de simulação.
- Conservação nas transferências explicitamente mensuradas, recursos finitos e não negativos, limites de caches respeitados.
- No perfil Leve, média de pelo menos 60 FPS e p99 de até 16,67 ms na travessia de referência. Meta preferencial de 90 FPS. RAM abaixo de 1 GiB.
- Orçamento ambiental experimental de 2 ms acompanhado por percentis, pico e atraso. Estado pendente deve convergir sob carga de exploração normal.

## Correções verificadas

| Prioridade | Causa | Correção e evidência |
| --- | --- | --- |
| P0 | A fila de dispersão podia pedir a gravação de uma célula sem população residente. A gravação pressupunha uma coorte em memória e o gerador também descartava destinos descarregados. | O registro aceita só depósitos, preserva a população anterior e entrega a soma uma vez após recarga. O teste deposita em três sessões, grava uma coorte, reabre e verifica 3,5 sementes e ausência de duplicação. |
| P1 | A contribuição de nascentes para lagos era multiplicada por um estado suavizado com o clima do explorador. | A recarga persistente de cada bacia vem da sua própria amostra regional. O teste altera o estado global do observador e obtém o mesmo volume no lago, enquanto a bacia sob chuva recebe mais água. |
| P1 | Alterar uma célula ecológica invalidava os buffers de vegetação de todos os chunks ativos. O início de uma população examinava todo o catálogo repetidamente. | Revisões passam a acompanhar cada chunk. O filtro de ocorrência por região é determinístico e antecede o cálculo de habitat. A capacidade e o catálogo mantêm a mesma formulação. |
| P2 | Cada célula alocava direções e reconstruía vetores no transporte de umidade. | As quatro faces usam os componentes do vento diretamente. Testes em cinco seeds conferem conservação, continuidade e igualdade entre tamanhos de lote. |
| P2 | A chuva clara contrastava excessivamente à noite e tinha bordas duras. | As gotas usam luz diária e bordas graduais. [Comparativo na mesma câmera](screenshots/estabilidade_chuva_noturna.png) |

## Cenários causais

| Caso | Resultado observado | Cobertura |
| --- | --- | --- |
| A. Chuva | O lago sob chuva ganhou mais volume. A resposta inicial permaneceu gradual. | Bacias controladas, mesma configuração fora da precipitação. |
| B. Seca | A amostra de quatro parcelas sob seca teve menor riqueza e biomassa ao fim de 100 anos. O estoque de água permaneceu finito. | Cinco seeds em parcelas. O efeito sobre todos os rios permanece por validar. |
| C. Recuperação | A chuva recarregou a água disponível e aumentou a germinação numa parcela com banco de sementes persistente. | Teste controlado com uma espécie terrestre e condições de habitat equivalentes. |
| D. Ciclo anual | Verão e inverno diferem em duração do dia e as espécies testadas respondem de forma distinta. O ciclo também afeta a luz vista em jogo. | Grades compactas e cenários gráficos. |
| E. Rio no deserto | Por parcelas, o deserto com rio manteve população e rios sem plantas terrestres submersas na auditoria geométrica. | Ecologia agregada e malhas em testes próprios. Falta um trajeto que acompanhe um único rio por todo o deserto até a desembocadura. |
| F. Região distante | A população voltava do disco com o mesmo estado e recuperava dias pendentes ao ser visitada. Depósitos sobrevivem enquanto a célula está fora da janela. | Descarregamento, reabertura, projeção local e avanço até o dia 1.000. |
| G. Mundos independentes | WorldIDs distintos, backup do estado da sessão e persistência de lago confirmados. | Testes automatizados de persistência. |

Água de lago usa m³ e m³/s. Os testes fecham volume inicial + entradas = volume final + evaporação + infiltração + extravasamento no passo controlado. Para vegetação, água disponível, nutrientes e cobertura são índices limitados. Os testes conferem limites e estoques, junto da integridade dos depósitos de sementes. A conservação volumétrica entre todos os subsistemas continua em aberto.

## Ecologia prolongada

`Testar.ps1 -Prolongado` concluiu três roteiros em 43,10 s. Os nove cenários em cinco seeds passaram por 1, 10 e 100 anos. Dois cenários representativos também chegaram a 500 e 1.000 anos. As médias incluem todas as parcelas de cada execução.

| Cenário | Ano | Indivíduos esperados | Espécies presentes | Biomassa | Germinações / mortes / sementes acumuladas |
| --- | ---: | ---: | ---: | ---: | --- |
| Normal | 500 | 30,1 | 2,4 | 27,64 | 1.911,23 / 2.004,07 / 4.037,63 |
| Normal | 1.000 | 30,5 | 2,0 | 27,65 | 3.895,27 / 3.987,40 / 8.378,28 |
| Deserto com rio | 500 | 5,2 | 2,2 | 6,86 | 278,82 / 354,35 / 649,58 |
| Deserto com rio | 1.000 | 5,2 | 2,2 | 6,85 | 540,82 / 615,97 / 1.266,55 |

O cenário normal conservou biomassa, mas a riqueza média caiu de 16,8 espécies no primeiro ano para 2,0 no milésimo. O solo pobre chegou a cobertura nula aos 100 anos. A escala da parcela restringe fontes de recolonização e a fertilidade usa índices provisórios. A trajetória fornece um alerta ecológico, sem evidência suficiente para atribuir o resultado apenas a um desses fatores.

## Matriz de validação

`Testar.ps1 -Grafico` completou 20 roteiros sem falhas em 108,58 s. A auditoria hídrica inspecionou 37 chunks, 11.806 faces, 10.206 bordas e 492 passos de lago. Em lagos profundos, os 6.607 pontos chegaram a 8,93 m de profundidade. A distribuição inspecionada registrou 4.751 plantas em terra e 27 rochas em água. O teste gráfico exercitou viagens, restauração climática e a verificação integrada do laboratório. A execução independente `Testar.ps1 -Memoria` completou a varredura em 12,19 s com crescimento de memória estática dentro do limite de 14 MiB.

| Etapa | Resultado | Evidência e limites |
| --- | --- | --- |
| 1. Geração e streaming | APROVADO COM RESSALVAS | Seeds, costuras, colisões, descarregamento e retenção têm testes próprios. A estabilidade de tempo de quadro é avaliada separadamente no benchmark. |
| 2. Renderização | APROVADO COM RESSALVAS | O comparativo em Compatibility confirmou contraste mais suave da chuva à noite. A inspeção artística dinâmica de todas as estações e horários ainda tem cobertura parcial. |
| 3. Materiais | APROVADO COM RESSALVAS | A suíte cobre receitas, continuidade, diferenciação, dimensões, mipmaps e repetibilidade. Não houve revisão manual de cada textura genética em todas as idades. |
| 4. Hidrologia | APROVADO COM RESSALVAS | As amostras confirmam conservação local e independência do observador nos lagos. O fechamento entre atmosfera e bacias e o efeito sobre todos os rios continuam pendentes. |
| 5. Flora e DNA | APROVADO COM RESSALVAS | Identidades, quotas por habitat e raridade, diversidade geométrica e morfologia têm cobertura automatizada. A revisão manual de todos os exemplares segue pendente. |
| 6. Tempo | APROVADO | Calendário, pausa, recarga, FPS diferentes e alteração do tempo durante a exploração fazem parte dos testes. |
| 7. Flora contínua | APROVADO COM RESSALVAS | Evolução, estado persistente, dispersão fora da janela e retomada foram testados. O declínio de riqueza em parcelas fechadas exige investigação. |
| 8. Geografia | APROVADO | Extensão, precisão, oceanos, fronteira, mapas, dois biomas e independência de WorldIDs foram verificados por amostragem. |
| 9. Agendador | REPROVADO | O limite de 2 ms e a recuperação após aceleração ainda apresentam excessos. |
| 10. Clima | APROVADO COM RESSALVAS | Transporte, continuidade, chuva e recarga regional têm testes. A atmosfera acoplada à flora e à água por séculos no mapa inteiro permanece NÃO TESTADA. |
| 11. Estações | APROVADO COM RESSALVAS | Duração do dia e fenologia foram verificadas em cinco seeds. A percepção da renovação foliar à distância ainda depende da cobertura agregada. |

Ficam fora desta evidência a medição isolada de memória gráfica compartilhada, a inspeção em vídeo de cada estado climático e a validade de longo prazo para todas as regiões juntas. O renderizador Compatibility do equipamento não oferece uma separação útil entre memória gráfica compartilhada e RAM residente pelo script. O roteiro automatizado registra tempos e capturas pontuais, e a simulação prolongada usa parcelas ou grades compactas para manter o custo verificável.

## Benchmarks

Intel Core i5-1235U, Intel UHD com OpenGL 3.3 e driver 32.0.101.7088, Windows 11 Pro, 16 GB. Godot 4.7.2 Compatibility. Perfil Leve a 1280 × 720, seed 28491, raio três e sombras ligadas. A base usa a tag de checkpoint e as duas passagens finais usam o código de jogo de `78515e1`. A tabela conserva cada passagem para mostrar a variação. As três colunas de cada linha seguem a ordem base, revisão 1 e revisão 2.

| Cena | FPS médios | p95 em ms | p99 em ms |
| --- | --- | --- | --- |
| Floresta | 116,96 / 118,97 / 119,46 | 9,74 / 8,90 / 9,31 | 14,51 / 13,76 / 12,07 |
| Deserto | 108,45 / 119,46 / 120,21 | 14,73 / 8,85 / 9,10 | 15,66 / 11,22 / 9,57 |
| Transição | 117,96 / 119,71 / 119,95 | 9,25 / 8,87 / 9,27 | 14,41 / 10,51 / 9,91 |
| Travessia de 128 m | 106,33 / 116,22 / 118,34 | 15,53 / 10,30 / 9,47 | 18,77 / 15,56 / 14,41 |
| Percurso costeiro de 384 m | 115,96 / 92,99 / 118,84 | 10,79 / 17,57 / 9,35 | 15,55 / 24,23 / 13,07 |
| Chuva intensa | 88,83 / 117,89 / 118,96 | 17,59 / 10,01 / 9,66 | 19,50 / 14,03 / 13,18 |
| Salto de 120 dias no clima | 117,51 / 116,40 / 115,15 | 9,71 / 10,83 / 11,00 | 15,52 / 14,84 / 16,30 |

RAM residente de pico foi 497,9 / 510,0 / 499,8 MiB. A travessia gerou 98 chunks em todas as passagens, com média de 136,04 / 108,05 / 61,33 ms e colisão disponível nas 76 amostras de cada passagem. Os custos refletem processos abertos, compilação e latência de execução, e uma passagem não isola a causa das diferenças. Na travessia, o 1% low foi 50,28 / 62,81 FPS nas duas revisões, e o 0,1% low foi 39,19 / 46,57 FPS. A base registrava o pior quadro, sem separar esses indicadores.

O custo ambiental na travessia foi de 0,468 / 0,252 ms no p95 e 0,730 / 0,598 ms no p99. O pico ambiental durante os saltos do roteiro da fundação foi de 4,74 / 8,47 / 5,78 ms. Dos saltos testados nos benchmarks de clima, ainda restavam cerca de 21 / 43 / 18 dias climáticos após a janela de observação. A recuperação varia entre passagens, e os picos da agenda durante aceleração continuam acima de 2 ms. No percurso costeiro a fila da agenda foi a zero e os caches chegaram a seis regiões hídricas e 81 células ecológicas. O p99 acima de 16,67 ms na primeira passagem costeira continua como evidência de irregularidade.

O roteiro adicional `Medir.ps1 -Perfil Leve -Hidrologia` encontrou 73 trechos, 33 nascentes, 20 lagos e três quedas na região medida. Rio, cachoeira e lago tiveram respectivamente 119,01 / 119,72 / 120,21 FPS e p99 de 14,31 / 9,44 / 9,58 ms. O pico residente foi de 468,3 MiB. Esse roteiro tem cobertura de cenas específicas e não fornece uma comparação pareada com o checkpoint inicial.

| Trabalho no salto da fundação | Pico na base em ms | Pico na revisão 1 em ms | Pico na revisão 2 em ms |
| --- | ---: | ---: | ---: |
| Clima | 0,548 | 0,488 | 0,420 |
| Água | 0,791 | 1,375 | 0,692 |
| Flora | 4,570 | 4,269 | 5,546 |
| Projeção ecológica | 3,020 | 6,874 | 3,329 |
| Luz e estação | 0,645 | 0,462 | 0,697 |
| Gravação no roteiro isolado | 0,224 | 0,223 | 0,084 |

A projeção e a flora geraram os maiores picos ambientais. A medição de gravação é de uma sessão de benchmark sem save de jogador. O custo de I/O em uso real só tem evidência funcional. Na chuva intensa, a GPU do viewport mediu 5,37 / 5,10 / 5,63 ms. Os dados completos das três medições finais estão nos relatórios estruturados.

## Gate da etapa 12

**Bloqueado.** A travessia padrão passou o limite de FPS, p99 e RAM nas duas passagens finais. A estabilidade de quadro no litoral e o orçamento ambiental em saltos ainda falharam em parte das medições. A queda de riqueza no microcosmo florestal pede investigação em uma região conectada com migração. O balanço fechado entre atmosfera, solo provisório, rios e flora permanece fora da cobertura comprovada.

## Arquivos e reprodução

A revisão de solo e tecidos mantém estes resultados como referência histórica. [Validação das etapas 12 e 13](SOIL_RESOURCES.md)

- Integração e estado em `core/seeds/world_seed.gd`, `procedural/biomes/climate_grid.gd`, `procedural/hydrology/hydro_region.gd`, `procedural/hydrology/hydrology_manager.gd`, `procedural/flora/flora_population.gd` e `procedural/flora/world_ecology.gd`.
- Projeção e ferramentas de jogo em `world/chunk_manager.gd`, `scenes/world_demo.gd`, `debug/performance_laboratory.gd`, `rendering/painterly_rain.gd` e `rendering/painterly_rain.gdshader`.
- Infraestrutura em `Testar.ps1`, `Medir.ps1`, `tools/Relatorio.ps1` e `benchmarks/measure_world.gd`. Regressões em `tests/test_climate_grid.gd`, `tests/test_world_ecology.gd`, `tests/test_flora.gd` e `tests/graphics_smoke.gd`.
- Os comandos e modos de teste estão em [TESTING.md](TESTING.md). O protocolo está em [PERFORMANCE.md](PERFORMANCE.md). Para comparar o código, use `git diff --name-status world-foundation-stabilization-base..HEAD`.

## Validação da etapa 14

As novas verificações do catálogo cobrem identificação legada, compatibilidade, transmissão de variedade, serialização e reconhecimento visual. O gate ambiental de 2 ms e a estabilidade demográfica por 100 anos em ecossistemas conectados exigem validação independente. [Relatório da flora genética global](GLOBAL_FLORA.md)

## Estabilização 2.0

A auditoria das catorze etapas está em [WORLD_STABILITY_2.md](WORLD_STABILITY_2.md). Os contratos de [propriedade](DATA_OWNERSHIP.md), [simulação](SIMULATION_PIPELINE.md), [balanço](RESOURCE_BALANCE.md) e [escala](SCALABILITY_REPORT.md) detalham a evidência e os limites.

Na preparação da etapa 15, o benchmark clássico confirmou um pico ambiental de 5,818 ms no salto de 120 dias e 53,29 FPS no 1% low da travessia. A versão seguinte ativa os 12 biomas para novos mundos. Os gates de estabilidade ecológica prolongada e conservação de água no mundo inteiro permanecem em aberto. [Validação do mundo regional](REGIONAL_BIOMES.md)
