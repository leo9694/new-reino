# Fundação do mundo

## Auditoria inicial

O checkpoint `45e5f39` já integra relógio, ciclo de luz, 200 genomas, flora agregada com representantes, persistência por célula e origem flutuante. A cena de referência de 256 m tem um gerador próprio. A cena principal usa coordenadas ilimitadas. Seus saves ecológicos são indexados por seed e assinatura geográfica.

A hidrologia calcula fluxo e acumulação em regiões de 1 km. As conexões usam portais compartilhados em divisas regionais. As regiões são calculadas em um worker e guardadas em cache. O escoamento e o volume dos lagos avançam por um relógio separado ligado ao frame. O volume regional desaparece quando o cache é descartado. A flora recebe umidade e profundidade; seu orçamento e o de streaming são independentes.

Já existem testes ecológicos de 1, 10 e 100 anos, testes de relógio, auditoria de rios e lagos e testes gráficos. A referência anterior registrou 108,94 FPS na travessia, p95 de 15,06 ms, p99 de 19,24 ms e 444 MiB no perfil Leve. O agendador começa com 2 ms de orçamento para iniciar trabalho ambiental em lotes.

## Geografia finita

O mundo principal começa com 64 × 64 km e gera chunks de 64 m conforme a câmera avança. **F1 → Mundo** aceita largura e comprimento independentes entre 4 e 128 km, nos seis tamanhos predefinidos. **Regenerar ambiente** abre ou cria a receita correspondente. **Seed aleatória** cria uma receita com outra seed. **F1 → Geografia** lista os saves, exibe o WorldID e permite reiniciar a mesma receita em outro save.

A envoltória combina domain warping, uma máscara continental e ruído fractal de cristas. Sua parte central reaproveita o relevo da revisão anterior. A faixa oceânica externa converge para um fundo contínuo. A água de mar usa um plano visual de horizonte, com nível lógico de −44 m. Em terra, as alturas, materiais, portais de água e células de flora usam coordenadas globais. A origem flutuante permanece ativa. O movimento termina no limite já dentro do oceano. Chunks que intersectam uma borda parcial podem preencher a grade até o final do bloco de 64 m, com a parte exterior sempre submersa.

O atlas em **F1 → Geografia** tem 128 × 128 amostras por camada, independentemente do tamanho do mundo. Ele calcula áreas aproximadas em um worker e publica as imagens na thread principal. O botão para ir ao ponto selecionado usa a câmera livre. A camada hidrográfica mostra os portais de bacias de 1 km. O potencial vegetal deriva das condições de habitat. A camada de simulação mostra as células realmente acompanhadas no cache.

## Persistência

Cada WorldID tem manifesto com seed, dimensões, parâmetros geográficos, data UTC e versões. O arquivo de sessão guarda relógio, posição, orientação e estado hídrico global. Duas versões da sessão permitem recuperar a última cópia válida. Células visitadas e volumes lacustres modificados usam arquivos esparsos próprios. A gravação publica um temporário por renomeação. A geometria, as texturas e os mapas são refeitos por receita. O mundo fica congelado fora do jogo.

Os saves do mundo infinito permanecem em seus caminhos originais. A interface atual abre apenas manifestos compatíveis. A mesma seed gera um mundo finito novo, pois o litoral muda a geografia e os habitats; a revisão anterior continua disponível pelo Git. Reiniciar o mundo cria outra identidade e mantém o save anterior.

## Agenda ambiental

O relógio avança em passos fixos de física. A agenda executa até uma fatia de cada tarefa elegível por frame, prioriza os dados ambientais antes da flora e usa envelhecimento de prioridade para retomar tarefas pendentes. O processamento de água avança em intervalos lógicos de 15 minutos. A revisão inicial oferece 0,70 ms de flora por despacho e 2 ms compartilhados. A gravação periódica de uma célula roda em uma tarefa própria. O streaming e a preparação dos recursos gráficos mantêm seus orçamentos separados.

Em **F1 → Desempenho**, é possível ajustar o orçamento, pausar tarefas para diagnóstico, ver p95/p99 e medir o percurso que estiver fazendo. A exportação JSON registra a medição atual e a anterior, incluindo seed, resolução, perfil e distância. A RAM do painel é a memória monitorada pela Godot. A RAM residente do processo é medida por `Medir.ps1`. O custo de GPU só aparece quando o viewport fornece a medição.

## Limites avaliados

- As bacias ainda usam vazão de contorno aproximada. A rede regional conecta portais a regiões vizinhas e ao mar, mas a vazão de um rio longo não acumula uma bacia continental inteira.
- A flora distante fica agregada por células e usa os habitats e portais da geografia finita. Regiões de 1 km são chaves de inspeção. Um simulador populacional separado por região inteira e um histórico climático ainda não existem. A reativação pode divergir da simulação diária contínua.
- A cobertura global no mapa é uma previsão de habitat. O estado ecológico observado aparece na camada de simulação ativa. As nove plantas individuais próximas representam coortes.
- Caches ativos têm limites por contagem. A estimativa do cache botânico mede os dados úteis das texturas, sem incluir alocações do driver. A projeção, publicação de malha e gravação variam de custo e uma operação iniciada pode concluir acima do orçamento.

## Benchmark integrado

Godot 4.7.2 Compatibility OpenGL 3.3, Intel UHD driver 32.0.101.7088, Windows 11, Core i5-1235U e 16 GB. Perfil Leve, 1280 × 720 internos e de janela, sombras ativas, raio três, seed 28491. O trecho central usa as mesmas coordenadas e o percurso de 128 m da revisão `45e5f39`. A repetição inicial da base foi interrompida com a janela minimizada. A comparação usa a medição completa preservada em [FLORA.md](FLORA.md). Na medição estendida, a janela foi restaurada quando minimizada entre etapas e os tempos de viewport foram ativados para a hidrologia.

| Cena | FPS base → atual | Média atual (ms) | p95 atual (ms) | p99 atual (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 119,70 → 100,87 | 9,91 | 17,69 | 23,61 |
| Deserto | 119,20 → 118,57 | 8,43 | 9,37 | 14,07 |
| Transição | 119,96 → 115,09 | 8,69 | 11,02 | 17,10 |
| Travessia de 128 m | 108,94 → 116,41 | 8,59 | 9,56 | 15,22 |
| Rio | 75,40 | 13,26 | 19,99 | 22,51 |
| Cachoeira | 116,17 | 8,61 | 10,69 | 16,19 |
| Lago | 102,12 | 9,79 | 16,41 | 20,15 |
| Lago profundo | 113,03 | 8,85 | 13,10 | 15,73 |
| Avanço de 120 dias | 111,09 | 9,00 | 14,25 | 19,77 |
| Percurso costeiro de 384 m | 118,49 | 8,44 | 9,43 | 13,34 |
| Fronteira de 64 km | 114,23 | 8,75 | 13,47 | 19,34 |

A travessia teve colisão nas 76 amostras e pico de 50,01 ms. Os 98 chunks da travessia levaram em média 122,84 ms para gerar e publicar, ante 119,34 ms na base. A execução estendida inteira chegou a 514,6 MiB residentes. Ela inclui oceano, atlas, cachoeiras, dois lagos, acumulação de caches e flora acelerada. Na travessia costeira de 32 segundos, a colisão estava pronta nas 161 amostras. O roteiro terminou esse percurso com oito regiões hídricas, 81 células ecológicas, cinco tarefas registradas e nenhuma tarefa pendente no frame amostrado.

No salto de 120 dias, a célula central chegou ao destino e cinco plantas novas estavam visíveis. O maior atraso remanescente era de um dia em uma célula de atualização semanal. A primeira medição da agenda registrou pico de 18,16 ms e 301 frames acima dos 2 ms até esse ponto.

### Revisão com preparação de malhas em worker

A preparação das malhas da flora viva passou a usar o mesmo worker das texturas. Ele entrega arrays e a thread principal cria o recurso gráfico. O cache continua limitado e a malha anterior fica em uso até a substituta estar pronta.

A repetição com `-Perfil Leve -Ceu -Fundacao -Capturar`, sem ativar a instrumentação do viewport para hidrologia, registrou 120,00 FPS na floresta, 119,21 no deserto, 113,29 na transição e 116,55 na travessia. Na travessia, p95 de 11,79 ms, p99 de 16,24 ms e pico de 43,58 ms. Os 98 chunks registraram 87,47 ms de geração e publicação em média. A flora acelerada marcou 115,79 FPS e p99 de 15,83 ms, com cinco representantes visíveis e a fila sem células pendentes além da sua frequência.

Nessa passagem, o pico da agenda até o avanço foi de 9,93 ms, com 145 frames acima dos 2 ms. Os máximos por tarefa foram 8,25 ms na projeção, 4,64 ms na flora, 0,51 ms na água, 0,35 ms na iluminação e 0,17 ms na gravação. O orçamento continua aproximado. A comparação de picos é observacional, pois o primeiro roteiro também mediu vistas hídricas. A estabilidade em sessões de várias horas permanece sem medição.

Na versão final do percurso costeiro, 119,27 FPS, p95 de 8,92 ms e p99 de 12,02 ms. A fronteira atingiu 120,21 FPS e publicou 28 chunks sem flora espúria na faixa oceânica. O pico residente da repetição foi de 477,0 MiB. [Litoral com desembocaduras](screenshots/fundacao_litoral.png) · [Atlas mundial](screenshots/fundacao_mapa.png)

A suíte final `Testar.ps1 -Grafico` passou em 139,92 s. Ela cobriu a fronteira da cena principal a 31.999 m, o fechamento e a recarga do save, o relógio com o laboratório aberto e fechado, o atlas 2D, a publicação botânica pelo worker e a ecologia de 1, 10 e 100 anos em cinco seeds.
