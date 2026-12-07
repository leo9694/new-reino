# Reformulação visual dos biomas

## Geração no mundo jogável

A receita regional v2 conserva os contornos e destinos do atlas v1. As novas formas de relevo são combinadas com pesos contínuos em coordenadas globais. O deserto ganha dunas mais largas e cortes arenosos, as cordilheiras ganham cristas altas, a savana perde parte do relevo de fundo e o pântano ganha baixadas e canais. A hidrologia usa esse terreno para rotear vazão e calcular volume e nível das depressões. Na região alagada, ela admite bacias mais rasas. O solo e a vegetação continuam consultando inundação e umidade.

A abertura prepara a v2 automaticamente se o último mundo era anterior. A seed, as dimensões e o relógio passam para outro WorldID. A posição a pé é reprojetada para o terreno novo, com retorno ao ponto de entrada caso ela caia no mar. A simulação de água, flora e clima da nova geografia recomeça nesse WorldID. Os arquivos anteriores seguem acessíveis pela lista de saves.

## Identidades visuais

| Bioma | Relevo, solo e flora |
| --- | --- |
| Floresta Baixa | Colinas, manchas de verde luminoso, terra clara e árvores arredondadas |
| Grande Deserto | Dunas mais largas, cortes de terracota, cristas de areia e cristais âmbar |
| Floresta Equatorial | Dossel alto e fechado, raízes tabulares, trepadeiras pendentes e manchas orgânicas escuras |
| Floresta Tropical | Solo avermelhado, palmeiras, árvores frutíferas e clareiras com mais flores |
| Floresta dos Titãs | Gigantes de 35 m antes da variação de escala, raízes largas, samambaias grandes e depósitos violetas |
| Floresta Temperada | Copas caducifólias, solo de cobre e padrões de serrapilheira |
| Floresta Boreal | Coníferas em cone, sub-bosque escuro, musgo e cristais azul-gelo |
| Tundra Glacial | Solo congelado, flores rasteiras e depósitos ciano |
| Cordilheiras Alpinas | Picos mais altos, paredes de pedra cinza-azulada, cascalho e vegetação esparsa |
| Savana Dourada | Relevo mais aberto, gramíneas altas e árvores de copa larga |
| Pântano Ancestral | Baixada com lama escura, água lenta, raízes arqueadas, musgo pendente e folhas flutuantes |
| Floresta Luminescente | Raízes e cascas com emissão, frutos pendentes, copas azuladas, cristais e manchas emissivas no solo |

Os 12 materiais regionais usam superfícies procedurais de 64 × 64, repetição periódica e mipmaps. O banco existente gera as imagens em segundo plano e publica um array de texturas compartilhado. A influência regional diminui nas fronteiras e nas encostas. A umidade vem do mesmo campo usado para as margens. A lama, os depósitos congelados, a serrapilheira e as dunas usam padrões distintos. A água interpola tons por vértice a partir do atlas.

Os depósitos cristalinos substituem os antigos marcos rochosos altos na geração regional. A malha compartilhada contém prismas de quatro a seis lados com pontas inclinadas e fragmentos menores. O espaçamento continua seguindo a geologia do espalhador. A flora mantém projeção por cobertura ecológica, MultiMesh e LOD. As variantes botânicas preservam SpeciesID, família e gênero enquanto ajustam formatos de folha e copa. Os efeitos emissivos usam shaders compartilhados.

Na floresta temperada, as copas passaram a usar o calendário local para variar entre verde novo, verde fechado, cobre e tons frios. A cobertura de folhas no solo ganha peso no outono. No pântano, as folhas flutuantes próximas consultam a profundidade efetiva e acompanham o nível publicado da água.

Na Floresta Tropical, o acabamento Painterly respeita o material de duas faces das palmeiras. A correção também vale para os juncos. As folhas das palmeiras mantêm a curvatura nos modelos simplificados, com 18 triângulos adicionais por palmeira no LOD intermediário e 14 no distante. As malhas continuam compartilhadas. O teste de natureza verifica a folhagem de 72 combinações de árvore, variante e LOD. A comparação abaixo alterna o material na mesma malha, câmera e seed `-1252060816`.

[Copa com o material anterior](screenshots/biome-overhaul/antes/copa_palmeira.png) · [Copa com o material corrigido](screenshots/biome-overhaul/depois/copa_palmeira.png)

Na Floresta Luminescente, todos os tufos de grama têm pontas turquesa ou violáceas. Eles usam o mesmo vento, a mesma projeção ecológica e o mesmo LOD da grama comum. Em rios e lagos, o brilho azul-turquesa segue as ondulações e aumenta à noite. A máscara da água é interpolada a partir do atlas. [Lago e gramíneas às 23h](screenshots/biome-overhaul/depois/bioma_12_agua.png)

## Galeria comparativa

Seed `-1252060816`, perfil Leve, 1280 × 720, sombras ligadas e Godot 4.7.2 Compatibility. O teste visita os destinos pelo laboratório, usa o rumo original da câmera, mantém o horário em 12h nas visitas diurnas e captura a Floresta Luminescente também às 23h. O piso novo altera a altura absoluta da câmera. As imagens estão sem a identificação do HUD.

| Bioma | Antes | Depois |
| --- | --- | --- |
| Floresta Baixa | [Abrir](screenshots/biome-overhaul/antes/bioma_01.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_01.png) |
| Grande Deserto | [Abrir](screenshots/biome-overhaul/antes/bioma_02.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_02.png) |
| Floresta Equatorial | [Abrir](screenshots/biome-overhaul/antes/bioma_03.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_03.png) |
| Floresta Tropical | [Abrir](screenshots/biome-overhaul/antes/bioma_04.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_04.png) |
| Floresta dos Titãs | [Abrir](screenshots/biome-overhaul/antes/bioma_05.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_05.png) |
| Floresta Temperada | [Abrir](screenshots/biome-overhaul/antes/bioma_06.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_06.png) |
| Floresta Boreal | [Abrir](screenshots/biome-overhaul/antes/bioma_07.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_07.png) |
| Tundra Glacial | [Abrir](screenshots/biome-overhaul/antes/bioma_08.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_08.png) |
| Cordilheiras Alpinas | [Abrir](screenshots/biome-overhaul/antes/bioma_09.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_09.png) |
| Savana Dourada | [Abrir](screenshots/biome-overhaul/antes/bioma_10.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_10.png) |
| Pântano Ancestral | [Abrir](screenshots/biome-overhaul/antes/bioma_11.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_11.png) |
| Floresta Luminescente, 12h | [Abrir](screenshots/biome-overhaul/antes/bioma_12.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_12.png) |
| Floresta Luminescente, 23h | [Abrir](screenshots/biome-overhaul/antes/bioma_12_noite.png) | [Abrir](screenshots/biome-overhaul/depois/bioma_12_noite.png) |

## Validação ambiental

A regressão headless incluiu clima, hidrologia, materiais, flora, persistência e streaming. A auditoria de destinos usou 141 seeds. Nos arredores do Pântano Ancestral, a auditoria visitou cinco quadrículas hidrográficas por seed e conferiu a altura do fundo e o volume relativo à capacidade das bacias.

| Seed do pântano | Células em bacias | Trechos de água | Volume inicial amostrado |
| --- | ---: | ---: | ---: |
| -1252060816 | 7.994 | 3.192 | 393.740,6 m³ |
| 28491 | 8.053 | 4.365 | 407.885,5 m³ |
| 19 | 3.973 | 4.189 | 153.545,9 m³ |

## Desempenho

`./Medir.ps1 -Perfil Leve -Luminescencia -Seed -1252060816`. Câmera fixa às 23h em XZ (2000, -6000), 10 segundos após o streaming, raio 3, sombras ligadas e 1280 × 720. Godot 4.7.2 Compatibility, Intel Core i5-1235U, Intel UHD Graphics e 16 GB. Builds `df486a3` e `8c3fff6`.

| Medida | Antes | Depois |
| --- | ---: | ---: |
| FPS médio | 118,62 | 117,92 |
| 1% low | 67,37 FPS | 61,10 FPS |
| Frame time p95 | 9,48 ms | 9,13 ms |
| Frame time p99 | 13,93 ms | 14,11 ms |
| Geração média de 49 chunks | 93,95 ms | 184,91 ms |
| Pico de RAM residente | 521,9 MiB | 532,6 MiB |

A primeira medição da reformulação encontrou o limite de parâmetros por instância do Compatibility. As copas sazonais passaram a usar os dados da malha, e os parâmetros de bioma ficaram restritos ao material de terreno. A sessão final carregou a área em 45,96 s, com quadros isolados abaixo de 60 FPS durante a medição de 10 segundos. Outra execução apresentou quatro chunks pendentes após 60 s. A geração e a espera após escalas longas de teleporte são gargalos desta revisão. A travessia prolongada e o custo isolado dos outros biomas seguem sem medição.

Com os tufos luminescentes, a build `4c824d1` registrou 118,44 FPS de média, 63,23 FPS no 1% low, p95 de 9,37 ms, p99 de 13,05 ms e pico de 538,3 MiB no mesmo roteiro. A preparação levou 51,73 s, e a geração média dos 49 chunks foi de 195,34 ms. O teste gráfico confirmou a baixa emissão de dia e a ativação à noite.

Com toda a grama e a água luminescentes, a build `3f65493` registrou 61,60 FPS de média, 27,05 FPS no 1% low, p95 de 27,07 ms, p99 de 33,49 ms e pico de 556,5 MiB. A preparação levou 97,54 s. Outra instância da Godot estava em execução durante a medição, que descreve o desempenho sob essa carga compartilhada.

Na build de trabalho sobre `e22784a` com a correção das copas, `./Medir.ps1 -Perfil Leve -Regional -Seed -1252060816` percorreu a Floresta Baixa, o Grande Deserto e a Savana Dourada com raio 3 e sombras ligadas. A média ficou entre 116,01 e 116,71 FPS nas câmeras fixas. A travessia de 128 m na Floresta Baixa registrou 77,70 FPS, p95 de 22,23 ms e p99 de 33,59 ms. A geração levou 185,68 ms em média para 210 chunks e a RAM residente chegou a 626,6 MiB. Mesma Intel UHD, i5-1235U, Godot 4.7.2 Compatibility e resolução de 1280 × 720. O teste gráfico visitou os 12 destinos da mesma seed e confirmou a correção na Floresta Tropical.

## Limites da revisão

A inspeção mostrou áreas tropicais mais abertas em encostas e diferenças de composição com a seed. As quedas d’água seguem a rede de drenagem existente e aparecem conforme a geografia. As comunidades emissivas do solo e os efeitos de água foram validados nas capturas e consultas locais. A estabilidade genética e hídrica em escalas de séculos permanece nos ensaios de fundação.
