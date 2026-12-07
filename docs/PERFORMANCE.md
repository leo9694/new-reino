# Desempenho medido

## Condições

Medição de 30/11/2026 no Windows 11 Pro, Intel Core i5-1235U, Intel UHD 32.0.101.7088 e 16 GB de RAM. As cenas rodaram com Godot Standard 4.7.2 (ed1daf0bf), OpenGL 3.3, Compatibility e 1.280 × 720 internos. Os números descrevem a máquina e as rotas testadas.

`Medir.ps1` aguarda o streaming de cada vista, mede quatro segundos em cada região e percorre 128 m em 15 segundos, da floresta ao deserto, sem mudar de mapa. O relógio monotônico registra intervalos entre frames renderizados. FPS do pior frame é 1.000 dividido pelo maior intervalo em ms. Instâncias são as selecionadas para renderização na janela ativa, antes do descarte por câmera e distância. Objetos, draw calls e primitivas vêm dos monitores da Godot e incluem o HUD. O pico residente vem do `PeakWorkingSet64` da Godot amostrado pelo PowerShell.

## Perfil Leve

| Cena | FPS médio | FPS do pior frame | Frame médio | p95 | p99 | Maior frame | Draw calls | Primitivas | Objetos | Instâncias |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Floresta | 120,23 | 104,56 | 8,32 ms | 9,01 ms | 9,35 ms | 9,56 ms | 56,0 | 56.133 | 187,4 | 4.656 |
| Deserto | 120,24 | 90,63 | 8,32 ms | 9,05 ms | 9,59 ms | 11,03 ms | 48,0 | 37.397 | 180,0 | 4.629 |
| Transição | 120,28 | 101,91 | 8,31 ms | 9,06 ms | 9,44 ms | 9,81 ms | 49,0 | 39.710 | 181,0 | 4.444 |
| Travessia | 120,22 | 91,82 | 8,32 ms | 8,97 ms | 9,28 ms | 10,89 ms | 53,5 | 43.637 | 185,5 | 4.561 |

A seed 28491 produziu pesos de deserto de 0,000, 1,000 e 0,537 nos pontos registrados. A travessia amostrou as três faixas e encontrou colisão disponível em 76 de 76 amostras. O máximo nessa rota foi de 35 chunks retidos e cinco na fila. Os 60 chunks publicados durante o benchmark consumiram 23,79 ms de trabalho médio por chunk, distribuídos por vários frames. A maior fatia de geração foi 2,37 ms. O maior tick de streaming, incluindo atualização gráfica, foi 3,70 ms. Pico residente de **285,8 MiB**.

A [referência da Fase 01](PHASE_02_BASELINE.md) mediu 118,09 FPS e p99 de 14,30 ms em voo, com 261,9 MiB residentes de pico. A Fase 02 adicionou aproximadamente 24 MiB ao pico no perfil Leve. Ambas rodam perto dos 120 FPS observados na janela. As rotas e a composição das cenas diferem, o que limita a comparação a uma referência de custo no mesmo hardware.

## Demais perfis a 720p

| Perfil e cena | FPS médio | FPS do pior frame | Frame médio | p95 | p99 | Maior frame | Draw calls | Primitivas | Objetos | Instâncias |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Ultra Leve, floresta | 120,24 | 96,93 | 8,32 ms | 9,03 ms | 9,45 ms | 10,32 ms | 31,0 | 26.538 | 163,0 | 1.267 |
| Ultra Leve, deserto | 120,23 | 94,50 | 8,32 ms | 8,98 ms | 9,38 ms | 10,58 ms | 30,0 | 17.262 | 162,0 | 941 |
| Ultra Leve, transição | 120,19 | 92,95 | 8,32 ms | 9,07 ms | 9,45 ms | 10,76 ms | 33,0 | 19.837 | 165,0 | 1.094 |
| Ultra Leve, travessia | 120,21 | 101,04 | 8,32 ms | 9,00 ms | 9,30 ms | 9,90 ms | 33,2 | 20.637 | 165,2 | 1.070 |
| Equilibrado, floresta | 120,22 | 105,13 | 8,32 ms | 8,93 ms | 9,33 ms | 9,51 ms | 180,0 | 246.408 | 312,0 | 11.735 |
| Equilibrado, deserto | 120,22 | 104,37 | 8,32 ms | 9,08 ms | 9,35 ms | 9,58 ms | 164,0 | 155.404 | 296,0 | 13.241 |
| Equilibrado, transição | 117,25 | 58,51 | 8,53 ms | 9,85 ms | 14,70 ms | 17,09 ms | 172,0 | 169.453 | 304,0 | 11.300 |
| Equilibrado, travessia | 120,21 | 94,20 | 8,32 ms | 8,92 ms | 9,35 ms | 10,62 ms | 186,1 | 174.236 | 318,1 | 12.492 |

| Perfil | Pico RAM residente | Chunks gerados | Trabalho médio por chunk | Maior fatia de geração | Maior tick de streaming |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ultra Leve | 273,6 MiB | 30 | 23,99 ms | 2,89 ms | 2,92 ms |
| Leve | 285,8 MiB | 60 | 23,79 ms | 2,37 ms | 3,70 ms |
| Equilibrado | 368,5 MiB | 98 | 25,73 ms | 2,60 ms | 3,48 ms |

O maior aumento de carga apareceu no Equilibrado, que combina raio maior, mais instâncias e sombras. Na travessia, o perfil somou cerca de quatro vezes as primitivas e 3,5 vezes os draw calls do Leve. O Ultra Leve reduziu o pico residente em cerca de 12 MiB em relação ao Leve. Os três perfis ficaram abaixo de 33,3 ms por frame nos trechos medidos e abaixo de 1 GB de pico residente.

## Validação e limites

Os testes com cinco seeds verificaram reprodução, costuras em dois eixos, clima, malhas decorativas, distribuição, ausência de duplicação, descarregamento e regeneração após voltar a um local. A varredura headless incluiu 20 mudanças adicionais de centro, recentralização após mais de um quilômetro e verificação de limite de chunks e de memória estática. O teste gráfico cobre movimento real do controlador, salto, colisão após cruzar uma borda, teleporte, mapa e mudança de perfil.

Os ensaios gráficos de comparação usam 720p, inclusive no perfil Equilibrado. Memória gráfica compartilhada e sessões de longa duração ficaram fora das medições. O terreno mantém a mesma topologia em toda a janela ativa. O custo de geração por chunk e os contadores de renderização são medidos separadamente. [Performance da Godot](https://docs.godotengine.org/en/4.7/classes/class_performance.html)


A revisão de 01/12/2026 tem uma comparação própria, incluindo o custo por camada nos três perfis. [Benchmark da vegetação](VEGETACAO_DESEMPENHO.md)

## Minimapa de exploração

Medição de 04/12/2026 com Godot 4.7.2 Compatibility, Intel Core i5-1235U, Intel UHD 32.0.101.7088, Windows 11 e 16 GB de RAM. Roteiro `Medir.ps1 -Perfil Leve -Ceu`, 1280 × 720, seed 28491, raio três e sombras ativas. A travessia de 128 m registrou 118,15 FPS médios, p95 de 9,39 ms e p99 de 13,94 ms, com colisão disponível nas 76 amostras e pico de 451,9 MiB de RAM. Foram publicados 98 chunks, com média de 63,37 ms de geração e publicação. O minimapa amostra o relevo a cada 4 m em segundo plano e guarda até 36 blocos de textura. A medição descreve o jogo com o minimapa visível.

Com rios e lagos, uma repetição do mesmo roteiro registrou 104,04 FPS, p95 de 15,08 ms, p99 de 20,93 ms e pico de 459,9 MiB. Foram gerados 98 chunks, com média de 173,14 ms. Outra janela do jogo estava aberta durante a medição, portanto os números não isolam o custo da camada de água. Em duas passagens com essa janela aberta, trocar o traçado espesso pelo traçado fino reduziu os objetos médios reportados na travessia de 11.576 para 506.

## Protocolo de estabilização

`./Medir.ps1 -Perfil Leve -Ceu -Clima -Fundacao` executa a travessia de 128 m, o percurso costeiro de 384 m, cenas fixas, estados atmosféricos e saltos temporais. Use a mesma máquina, a mesma resolução e uma única instância gráfica em primeiro plano por passagem. O script grava dados de frame time, p95, p99, picos, tamanho da amostra e pico de RAM residente. O 1% low usa a média dos quadros mais lentos. O valor 0 para 0,1% low indica amostra com menos de mil quadros.

Os valores de CPU e GPU do viewport têm escopo diferente da agenda ambiental. O orçamento da agenda é avaliado por p95, p99, pico, fila e atraso lógico, e o streaming mantém seus próprios tempos. Os resultados desta revisão estão no [relatório de estabilidade](WORLD_STABILITY_REPORT.md).

O roteiro `-Solo` acrescenta um salto de 14 dias à medição de travessia. Os tempos de solo e tecidos são subconjuntos do trabalho da flora medido na mesma thread. Valores e limites estão no [relatório de solo e recursos](SOIL_RESOURCES.md).

A etapa 14 usa o mesmo roteiro `Medir.ps1 -Perfil Leve -Ceu -Solo`. O laboratório relata taxa de acerto para malhas e texturas. Os testes de escala medem criação, memória estática e consultas ao índice separadamente das quatro ou 24 coortes residentes. [Medições da etapa](GLOBAL_FLORA.md)

A estabilização 2.0 mantém o roteiro `Medir.ps1 -Perfil Leve -Ceu -Solo -Clima -Fundacao`. Exploração contínua fornece uma série por minuto de FPS, p95/p99, colisão disponível, retenção, atraso e memória estática. A escala gráfica usa câmera fixa e varia riqueza ou número de instâncias em ensaios separados. [Relatório comparativo](WORLD_STABILITY_2.md)

Use `Medir.ps1 -Perfil Leve -Regional -Solo` para a receita regional. O roteiro mede pontos fixos e uma travessia contínua, com o mesmo tamanho de janela e perfil do Marco A. [Resultados e diferenças entre os roteiros](REGIONAL_BIOMES.md#desempenho)
