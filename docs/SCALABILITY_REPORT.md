# Escala da flora e preparação de habitats

Os ensaios de escala vivem em catálogos descartáveis. O catálogo dos mundos continua com 200 espécies em dois biomas.

## Distribuição e computação

| Definições | Criação | Memória estática extra | Seleção fria / com cache | Passo com 4 / 24 coortes |
| ---: | ---: | ---: | ---: | ---: |
| 200 | 37,80 ms | 1,60 MiB | 112,4 / 0,6 µs | 144 / 339 µs |
| 500 | 90,34 ms | 3,94 MiB | 305,5 / 0,7 µs | 153 / 366 µs |
| 1.000 | 181,25 ms | 7,86 MiB | 601,7 / 0,7 µs | 149 / 339 µs |
| 2.400 | 499,65 ms | 18,85 MiB | 1.507,2 / 0,7 µs | 169 / 368 µs |
| 5.000 | 1.006,73 ms | 39,32 MiB | 3.346,9 / 0,8 µs | 155 / 389 µs |
| 10.000 | 1.975,30 ms | 77,75 MiB | 8.879,1 / 0,7 µs | 142 / 335 µs |

Godot headless 4.7.2 no Intel i5-1235U. O custo do passo com coortes fixas ficou na mesma ordem de grandeza. A ativação de uma região fria cresceu com a lista de candidatas e excedeu 2 ms a partir de 5.000 espécies neste ensaio. A duração de criação inclui a geração dos genomas.

## Doze perfis ambientais

O roteiro inclui floresta tropical, temperada e baixa, coníferas, savana, pradaria, deserto, pântano, tundra, montanhas, litoral e floresta fantástica. Usa temperatura, umidade, aridez, altitude, inundação e solo gerado; compara a consulta indexada à filtragem linear. Os nomes são rótulos de teste. A aridez é contínua entre os dois biomas atuais e algumas condições têm pouca ou nenhuma espécie compatível.

O registro tem espaço de IDs para 12 biomas; o resolvedor ambiental atual depende da aridez escalar. Novos habitats exigem eixos explícitos e testes de compatibilidade antes de atrelá-los ao catálogo. Faixas para uma espécie são referências ao mesmo genoma.

Na amostra de 200 espécies, a floresta baixa obteve 152 compatíveis, deserto 89, pântano 8, tundra 27 e montanha 2. A seleção indexada incluiu todos os fundadores elegíveis encontrados pela busca linear nos doze perfis.

## Riqueza local e densidade em Compatibility

SceneTree isolada, câmera fixa, sementes idênticas, materiais procedurais, MultiMesh, LOD 1 e máscaras de 64². A preparação de tecidos inclui a fila e a publicação em GPU. O pico residente do processo inteiro foi 299,8 MiB. A diferença de memória estática de cada rodada inclui reaproveitamento do renderizador e não representa a memória individual dos materiais.

| Grupo | Espécies | Plantas | Draw calls | Primitivas | Malhas | Tecidos |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Riqueza | 4 | 128 | 4 | 49.632 | 9,93 ms | 658,40 ms |
| Riqueza | 8 | 128 | 8 | 52.832 | 35,62 ms | 819,87 ms |
| Riqueza | 16 | 128 | 16 | 53.184 | 65,53 ms | 1.763,41 ms |
| Densidade | 8 | 64 | 8 | 26.416 | 32,44 ms | 856,97 ms |
| Densidade | 8 | 128 | 8 | 52.832 | 33,84 ms | 838,00 ms |
| Densidade | 8 | 256 | 8 | 105.664 | 36,88 ms | 861,58 ms |

Todos os bancos foram texturados. A taxa medida ficou próxima do teto de 120 FPS em todas as cenas isoladas; esse teto impede concluir quanto de margem gráfica sobrou. A riqueza adicionou lotes e preparações independentes, enquanto a densidade elevou primitivas com chamadas de desenho constantes.
