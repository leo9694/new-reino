# Estabilização ambiental 2.0

Checkpoint world-stability-2-base em 4453770. Os roteiros usam sessões temporárias ou o modo de benchmark. Os saves do jogador foram preservados.

## Critérios

60 FPS estáveis no perfil Leve a 720p, alvo de 90 FPS médios, aproximadamente 2 ms de orçamento ambiental, RAM residente abaixo de 1 GiB e resolução de P0/P1 antes de recomendar a expansão. FPS médio, percentis, perdas e atrasos são relatados separadamente.

## Auditoria inicial

A revisão parte de três riscos reproduzidos: picos em saltos do relógio, perda de diversidade em parcelas isoladas e ausência de balanço volumétrico ponta a ponta. A leitura do runtime também identificou truncamento silencioso nas remessas de sementes, retirada excessiva de matéria orgânica próxima de zero e trabalho repetido da projeção. As áreas e dependências estão em [Integração](SYSTEM_INTEGRATION.md), [Propriedade](DATA_OWNERSHIP.md) e [Simulação](SIMULATION_PIPELINE.md).

A inspeção de 146 scripts, shaders e cenas localizou 528 dependências estáticas entre scripts GDScript, sem ciclos nem referências literais ausentes nos caminhos inspecionados. Chamadas em runtime e caminhos montados dinamicamente foram tratados pela regressão, com a cobertura de cada roteiro.

## Estado das 14 tecnologias

| Etapa | Estado | Evidência e ressalva |
| --- | --- | --- |
| 1. Geração e streaming | Aprovada com ressalvas | Terreno, colisões, fronteira e troca de área exercitados. Os piores quadros de travessia seguem acima do alvo. |
| 2. Renderização artística | Aprovada com ressalvas | Compatibility e integração visual testados na cena. A inundação corrige a máscara da flora desde a primeira publicação. A revisão artística de todas as combinações de clima e estação segue parcial. |
| 3. Materiais procedurais | Aprovada com ressalvas | Ensaios de receitas, repetibilidade e mipmaps. Custos de geração não foram isolados em todos os shaders. |
| 4. Hidrologia | Reprovada no gate integrado | Testes locais, auditoria de malha, margens e lagos passaram. O acoplamento volumétrico de água superficial, solo e atmosfera segue aberto. |
| 5. Flora procedural | Aprovada com ressalvas | Catálogo e geração visual testados. Respostas por hábito ecológico cobertas por amostras. |
| 6. Relógio | Aprovada | Passos, calendário, pausa e restauração exercitados. |
| 7. Flora viva | Aprovada com ressalvas | Migração na rede de parcelas e retomada de células testadas. O mundo global e percursos com LOD distintos permanecem parcialmente cobertos. |
| 8. Geografia | Aprovada | Coordenadas, fronteira e independência de mundos verificadas. |
| 9. Agendador | Reprovada no gate de latência | Projeção fracionada e retenção validada. Uma célula ecológica ainda pode ultrapassar os 2 ms. |
| 10. Clima | Aprovada com ressalvas | Transporte regional, precipitação e microclima no teste. Recuperação histórica aproxima o salto e ainda registra atraso. |
| 11. Estações | Aprovada com ressalvas | Calendário, fenologia e mudança de paleta testados. Falta amostragem visual de todos os períodos no mundo. |
| 12. Solo e nutrientes | Aprovada com ressalvas | NPK local, limite radicular, decomposição e água contabilizados. Entradas e saídas de fronteira ainda são aproximadas. |
| 13. Recursos biológicos | Aprovada com ressalvas | Colheita sucessiva, tecido, biomassa e regeneração local testados. Consumo durável em várias regiões segue sem ensaio integrado. |
| 14. Catálogo genético | Aprovada com ressalvas | 200 SpeciesIDs preservados, raridade indexada e escala até 10.000 em memória. Mais de 2.400 definições aumentam o custo frio e a aridez escalar ainda limita habitats futuros. |

## Correções e cobertura integrada

As falhas de massa em trânsito, retirada de matéria orgânica, acesso radicular e proteção de arquivos estão descritas no [balanço de recursos](RESOURCE_BALANCE.md). A projeção ambiental deixou de percorrer toda a janela no mesmo quadro e de recolocar lotes já publicados na fila. Os cálculos de habitat reutilizam a adequação já resolvida e a vitalidade é calculada uma vez por célula. A remoção de cobertura fora da prévia restaura o buffer base, mantendo colisão e geografia.

**F1 → Ecologia** mostra chuva, temperatura, umidade, água, NPK, matéria morta, biomassa, geração de sementes, coorte dominante e histórico de uma célula. O painel pode fixar a célula observada, lê só estados residentes e para de amostrar ao ser fechado.

| Cenários | Evidência |
| --- | --- |
| A, B, C — chuva longa, seca, recuperação | Rede de três células ligadas; chuva intensa e seca impostas, hidratação cai e volta nas cinco seeds. Balanço fechado dentro de 0,002 mm. |
| D, E — solo pobre e mortalidade | Acesso radicular e crescimento limitado exercitados. Morte e reciclagem entram no balanço NPK da rede e no ensaio isolado. |
| F, G — sobrepastoreio e sustentabilidade | Retirada excessiva e sucessiva, redução de biomassa e regeneração gradual passaram. Equilíbrio sob consumo crônico em várias regiões permanece sem validação. |
| H — ciclo anual | Calendário, mudança de paleta, flora sazonal e envelhecimento em testes de coortes. Cobertura integrada por amostragem. |
| I, N — espécie compartilhada e diversidade | Identidade, parentesco, herança, filtros e condições sintéticas testados. A rede secular usa uma espécie inicial por seed; diversidade comunitária no mundo global continua em aberto. |
| J, K — Simulation LOD e mundos | Recarga, remessas descarregadas, equivalência do estoque, isolamento por WorldID e retomada passaram. Equivalência entre trajetórias distintas segue pendente. |
| L, M — rio em zona seca e extremo climático | Vazão, margem, lagos, seca, chuva intensa e salto temporal cobertos em roteiros complementares. O balanço da bacia conectada permanece em aberto. |

A rede apresentou dispersão nas cinco seeds e pelo menos duas células ocupadas ao fim de 1.000 anos por seed. O maior erro observado nessa execução foi de aproximadamente 0,00077 g/m² de NPK e 0,00125 mm de água. Um ensaio isolado terminou sem biomassa na seed 63827. A rede reduz a limitação por isolamento no cenário testado; ela não estabelece estabilidade ecológica do mundo inteiro.

O ensaio com consumidores matemáticos retirou 4% ou 100% do estoque de grama toda semana por 16 semanas. A retirada moderada deixou 0,366–0,583 kg/m². A retirada integral esgotou o estoque disponível, com retorno de 0,007–0,018 kg/m² após quatro semanas em quatro seeds; a quinta ficou sem recuperação mensurável no intervalo. As exportações de NPK foram verificadas com a tolerância documentada.

## Regressão e benchmarks

A base passou em 22 roteiros. A revisão passou em 23, incluindo o teste gráfico Compatibility e o novo teste integrado. O perfil ECOLOGY passou nos seis roteiros e o ensaio conectado de 1.000 anos foi repetido após a proteção de saves incompatíveis. Os logs JSON e Markdown são gerados em `.godot/stability/reports`.

Godot 4.7.2, seed 28491, 1280 × 720, perfil Leve, raio 3, sombras ativas, Intel Core i5-1235U e Intel UHD, Windows 11 e 16 GB. As duas passagens usaram `Medir.ps1 -Perfil Leve -Ceu -Solo -Clima -Fundacao`, sessões isoladas e o mesmo roteiro. São amostras pareadas por configuração; diferenças entre etapas de aquecimento e carga ainda afetam os números.

| Medida | Base 4453770 | Revisão c0434f1 |
| --- | ---: | ---: |
| Travessia de 128 m, FPS médio | 111,22 | 109,62 |
| Travessia, 1% low / 0,1% low | 43,89 / 27,38 FPS | 50,61 / 40,94 FPS |
| Travessia, p95 / p99 de quadro | 13,10 / 18,17 ms | 14,75 / 17,59 ms |
| Travessia, pico de quadro | 47,42 ms | 25,32 ms |
| Travessia, p95 / p99 ambiental | 0,484 / 0,916 ms | 0,365 / 0,736 ms |
| Travessia, draw calls / primitivas médias | 176,7 / 165.617 | 177,7 / 167.142 |
| Percurso costeiro de 384 m, FPS médio / p99 de quadro | 107,39 / 17,97 ms | 110,14 / 17,63 ms |
| Salto de fundação, FPS médio / p99 de quadro | 112,53 / 15,10 ms | 93,62 / 22,84 ms |
| Salto de fundação, pico ambiental | 8,277 ms | 6,515 ms |
| Projeção ecológica, pico no roteiro de fundação | 7,914 ms | 1,657 ms |
| Atraso ecológico após salto de 120 dias, 12 s de observação | 56 dias | 43 dias |
| Solo vivo, p95 / p99 ambiental | 3,358 / 5,129 ms | 2,066 / 2,830 ms |
| Solo vivo, p95 do trabalho de tecidos | 0,820 ms | 0,500 ms |
| Consulta regional de recursos | 2,342 ms | 2,387 ms |
| Geração média de 98 chunks | 122,398 ms | 61,067 ms |
| RAM residente de pico | 527,5 MiB | 510,0 MiB |

As 76 amostras de travessia e as 161 costeiras tinham colisão disponível nas duas passagens. Na neblina da revisão, o viewport registrou 2,563 ms de CPU e 5,347 ms de GPU; o tempo do viewport tem escopo diferente do tempo de quadro. O custo isolado da interface, toda a memória da GPU, a taxa dos caches gráficos por cena e uma segunda repetição pareada permanecem sem medição. A projeção e o atraso ambiental melhoraram, mas o tempo gráfico do salto de fundação ficou pior nessa passagem.

## Exploração contínua

O piloto de 60 minutos foi interrompido aos 34 min 35 s depois de o Windows minimizar a janela do benchmark pela segunda vez observada. Os checkpoints brutos de 10 min 09 s e 30 min 02 s incluem interrupções na entrega de quadros. A maior foi de 554,48 s. A janela estava minimizada, o processo respondia e o relógio avançava. Restaurar a janela sem tomar o foco retomou a publicação de frames. As primeiras duas interrupções de mais de 130 s ficaram sem verificação de estado da janela naquele instante.

Na amostra de 30 minutos, a RAM residente chegou a 748,2 MiB, a memória estática amostrada ficou entre 97,30 e 115,97 MiB, com máximo de quatro regiões hídricas e 81 células de flora. Houve seis amostras sem colisão em 4.908 verificações durante o percurso em voo. A fila ambiental estava zerada nos checkpoints; a maior defasagem ecológica medida foi de cinco dias. Os tempos de renderização dessa sessão incluem a interrupção do desktop e ficam fora da aceitação de estabilidade gráfica.

O roteiro revisado usa tempo real, registra pausas com quadros lógicos, passos físicos, foco e posição e encerra uma medição gráfica se a janela for minimizada ou deixar de publicar quadros por mais de cinco segundos.

A repetição controlada de 10 minutos completou 600,02 s com a janela visível. Registrou 103,19 FPS médios, pior p99 por janela de 21,68 ms, pico de quadro de 43,94 ms e pico ambiental de 6,952 ms. As 3.008 verificações de colisão passaram. A RAM residente de pico foi 539,4 MiB. A sessão reteve até 81 células de flora e quatro regiões de hidrologia, com fila ambiental zerada nas dez amostras por minuto. A validação gráfica contínua de 30 e 60 minutos permanece pendente.

## Gate da etapa 15

**Bloqueado.** A conservação local e a continuidade da sessão passaram nos roteiros exercitados. Permanecem a integração volumétrica atmosfera–solo–bacias, o alvo de 2 ms nos saltos, o 1% low abaixo de 60 FPS na travessia e a estabilidade da diversidade em escala global. O custo de ativar uma região fria também cresce quando há milhares de candidatas. [Escala genética](SCALABILITY_REPORT.md)

Os arquivos centrais da revisão ficam em `world/chunk_manager.gd`, `scenes/world_demo.gd`, `procedural/flora/`, `debug/ecological_integration_laboratory.gd`, `tests/test_ecological_integration.gd`, `tests/test_global_genome.gd`, `Medir.ps1` e `Testar.ps1`. A relação completa pode ser reproduzida com `git diff --name-status world-stability-2-base..HEAD`.
