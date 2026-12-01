# Paisagem Painterly v5

Esta revisão aplica a [referência de fantasia painterly](reference/painterly-fantasy.png) à geometria e à composição. O commit de referência é `7d95e3b`. As versões de paisagem e vegetação avançaram para 5. A mesma seed reproduz a v5, com posições de relevo e vegetação diferentes da versão de referência. A cena finita v1 permanece acessível pelo iniciador.

## O que mudou

- O [campo de terreno](../procedural/terrain/world_field.gd) combina colinas, vales, escarpas, dunas e mesas dentro da grade de chunks existente. Trilhas sinuosas usam coordenadas globais, abrem o centro da vegetação e se tornam mais discretas em solo árido. A entrada da cena orienta a câmera para uma vista que favorece abertura no primeiro plano e relevo ao fundo.
- As [malhas de vegetação](../procedural/geometry/vegetation_models.gd) reaproveitam cinco silhuetas de árvore, com raízes e bifurcações visíveis de perto, volumes de copa desiguais e variação de pigmento. Cactos ganham braços de alturas diferentes, costelas mais marcadas e uma variante florida. Flores claras, arbustos frios e tufos maiores acompanham as bordas das clareiras. A [distribuição](../procedural/biomes/scatter.gd) usa máscaras de bosque, floração, inclinação e umidade.
- As [formações rochosas](../procedural/geometry/rock_models.gd) usam lajes cortadas e inclinadas, com faces azuladas na floresta e violetas ou terracota no deserto. Os marcos preservam a silhueta nos três LODs.
- A [paleta](../rendering/world_palette.gd) e o [shader compartilhado](../rendering/painterly.gdshaderinc) combinam cores por vértice, rampas de luz e um grão direcional procedural. A pincelada de objetos sólidos diminui entre 19 e 34 m em profundidade de câmera. Ultra Leve desativa a amostra de textura. Os lotes continuam em MultiMesh.
- O [céu](../rendering/painted_sky.gd) usa um panorama procedural compartilhado, com nuvens pintadas e duas silhuetas de serra. A névoa azul mantém a separação entre planos. As serras do panorama são cenário distante estático. As colinas e escarpas dos chunks fazem parte do terreno explorável.

## Capturas

| Vista | Base | v5 |
| --- | --- | --- |
| Floresta | [Antes](screenshots/paisagem_antes_floresta.png) | [Depois](screenshots/paisagem_depois_floresta.png) |
| Deserto | [Antes](screenshots/paisagem_antes_deserto.png) | [Depois](screenshots/paisagem_depois_deserto.png) |
| Transição | [Antes](screenshots/paisagem_antes_transicao.png) | [Depois](screenshots/paisagem_depois_transicao.png) |

[Trilha ao nível do jogador](screenshots/paisagem_trilha_floresta.png) · [Árvores, flores e tufos](screenshots/paisagem_detalhe_floresta.png) · [Cacto](screenshots/paisagem_detalhe_deserto.png) · [Dois biomas em cinco seeds](screenshots/paisagem_seeds.png)

A primeira inspeção revelou pinceladas muito contrastadas, nuvens de tom quase uniforme e copas intermediárias com facetas marcadas. A revisão reduziu o contraste do grão, ampliou os gradientes do céu e suavizou as copas. As principais vistas e a galeria foram inspecionadas no Compatibility. A galeria usa raio de um chunk e uma câmera elevada para mostrar a composição. Usa as seeds 0, 1, −42, 28491 e 2147483647.

## Validação

Execute `./Testar.ps1 -Grafico` para conferir costuras, geometria, determinismo, retenção, navegação e laboratório. Os testes também verificam que a cor pintada coincide nas bordas, que o miolo da trilha mantém espaço livre e que os marcos de rocha são reconhecíveis em todos os LODs. A varredura longa também fiscaliza o progresso da publicação de chunks. Ela acusa uma fila parada por 140 frames e aplica um teto total de 600, pois a geração tem orçamento em tempo real por quadro. A suíte completa passou em 36,93 s com zero falhas.

## Benchmark antes e depois

Medição de 01/12/2026 em Windows 11, Intel Core i5-1235U, Intel UHD com driver OpenGL 3.3.0 32.0.101.7088 e Godot 4.7.2 Standard. Perfil Leve, 1280 × 720 na janela e no viewport, raio de dois chunks, áudio Dummy e sombras híbridas. Seed 28491, mesmos pontos horizontais e rumos de enquadramento, com altura e inclinação da câmera acompanhando o terreno de cada versão. Cada vista foi medida por quatro segundos. A travessia foi de 128 m em quinze segundos.

| Cena | FPS médio antes → v5 | Frame médio antes → v5 | p95 antes → v5 | p99 antes → v5 |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 102,35 → 117,20 | 9,77 → 8,53 ms | 17,44 → 9,84 ms | 25,47 → 17,05 ms |
| Deserto | 118,87 → 120,22 | 8,41 → 8,32 ms | 9,59 → 8,97 ms | 12,93 → 11,06 ms |
| Transição | 118,82 → 119,90 | 8,42 → 8,34 ms | 9,86 → 9,32 ms | 13,49 → 10,97 ms |
| Travessia | 118,35 → 117,44 | 8,45 → 8,52 ms | 9,26 → 10,31 ms | 14,85 → 15,54 ms |

| Cena | Draw calls antes → v5 | Primitivas antes → v5 | Instâncias nos chunks ativos antes → v5 |
| --- | ---: | ---: | ---: |
| Floresta | 98 → 96 | 77.053 → 72.828 | 3.892 → 3.616 |
| Deserto | 72 → 77 | 45.384 → 46.314 | 3.919 → 3.450 |
| Transição | 80 → 87 | 46.628 → 51.512 | 3.674 → 3.423 |
| Travessia | 85,3 → 87,8 | 51.055 → 56.535 | 3.699 → 3.385 |

As primitivas são informadas pelo renderizador e incluem os passes e o HUD. As instâncias contabilizam os lotes ativos, inclusive fora do enquadramento. A colisão do chão respondeu às 76 consultas nas duas travessias. O maior quadro na travessia foi de 20,68 → 21,08 ms. O tempo médio de construção de chunk foi de 88,17 → 73,47 ms, a maior fatia de 3,43 → 2,79 ms e o maior tick de streaming de 22,87 → 23,11 ms. O pico de RAM residente foi de 293,4 → 303,8 MiB. A base gravou três vistas e a medição final rodou sem capturas. As imagens v5 foram geradas em rodadas separadas com os mesmos recursos visuais.

As duas rodadas com capturas registraram médias de 104,55–120,21 FPS nas vistas e 110,67–120,08 FPS na travessia. O p99 da travessia variou de 9,47 a 20,24 ms. O pico residente com capturas foi de 308,7–309,8 MiB. As médias ficaram na faixa desejada no trecho testado, com quedas pontuais abaixo de 60 FPS nas rodadas mais lentas.

Para repetir, execute `./Medir.ps1 -Perfil Leve -Paisagem -Capturar`. A medição simples usa `./Medir.ps1 -Perfil Leve`.
