# Benchmark da vegetação

## Densidade igual nos quatro perfis

O perfil padrão continua sendo Leve. Os quatro perfis carregam os mesmos 49 chunks ativos e exibem a densidade integral de árvores, cactos, arbustos, flores, grama e rochas. A troca de perfil ajusta a resolução, as distâncias de simplificação das malhas, a qualidade dos materiais e as sombras. Os alcances de visibilidade dos lotes são comuns com as densidades padrão. A simulação local da flora e os controles manuais continuam disponíveis.

| Perfil | Resolução interna padrão | LOD de copas, rochas e outros elementos, próximo / intermediário | Sombras solares |
| --- | ---: | ---: | --- |
| Ultra Leve | 540p | Simplificado desde perto / 62 m | Contato |
| Leve | 720p | 16 / 65 m | 34 m |
| Equilibrado | 900p | 22 / 82 m | 68 m |
| Alto | 1080p | 38 / 116 m | 86 m e atlas de 4096 |

As distâncias de simplificação usam o centro de cada chunk, com margem para evitar trocas repetidas. Os tufos de grama têm distâncias próprias. O perfil não altera as posições procedurais.

O teste de travessia usa a seed 28491, câmera livre por 128 m, Godot 4.7.2 Compatibility, Intel Core i5-1235U, Intel UHD OpenGL 3.3 (32.0.101.7088) e Windows 11. Usamos `Medir.ps1 -Ceu` para a janela de espera após o streaming e `-ResolucaoDoPerfil` para testar o Alto em sua resolução interna padrão. A janela foi de 1280 × 720.

| Perfil | Resolução interna | FPS | Quadro médio (ms) | p95 (ms) | p99 (ms) | Geração média por chunk (ms) | Pico de RAM (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Leve anterior (`5da3ca6`, raio 2) | 720p | 105,81 | 9,45 | 16,61 | 17,99 | 81,62 | 404,7 |
| Leve atual | 720p | 118,61 | 8,43 | 9,25 | 14,34 | 59,68 | 435,8 |
| Alto | 720p | 108,68 | 9,20 | 15,11 | 16,46 | 76,36 | 493,0 |
| Alto | 1080p | 98,56 | 10,15 | 16,31 | 20,26 | 97,46 | 510,5 |

Houve colisão em todas as 76 amostras de cada travessia. O roteiro gerou 60 chunks na base e 98 com os perfis atuais. A vista fixa da floresta registrou 25.516 instâncias ativas, ante 9.979 no Leve anterior. Os tempos variam entre execuções. As rodadas iniciais com o tempo de espera menor foram interrompidas durante a preparação de chunks, e uma janela minimizada interrompeu uma medição.

Na mesma câmera da floresta, com os 49 chunks prontos, um teste de quatro segundos por perfil a 720p observou exatamente **25.516 instâncias ativas em cada perfil**. A mudança de representação aparece na quantidade de primitivas. O teste em janela também alternou os quatro perfis e verificou a quantidade de instâncias e a resolução. A suíte passou em 96,41 s.

| Perfil | FPS | p95 (ms) | p99 (ms) | Primitivas |
| --- | ---: | ---: | ---: | ---: |
| Ultra Leve | 118,70 | 9,18 | 14,62 | 138.957 |
| Leve | 118,72 | 9,28 | 14,99 | 212.595 |
| Equilibrado | 119,46 | 9,00 | 9,69 | 329.028 |
| Alto | 111,76 | 13,66 | 16,56 | 352.422 |

Comparação visual na mesma câmera em Compatibility com sombras solares ativas. A referência reproduz o raio e as densidades do Leve anterior no executável atual. [Valores anteriores](screenshots/densidade_leve_referencia.png) · [Leve atual](screenshots/densidade_leve_depois.png)

## Comparativo histórico

Execução em 01/12/2026 na Godot 4.7.2 Standard, Compatibility, OpenGL 3.3, Intel i5-1235U e Intel UHD com driver 32.0.101.7088. Os três perfis foram comparados a 1280 × 720, seed 28491, mesmas câmeras e travessia de 128 m. A referência é `d717b81`, medida no início do trabalho. Os FPS comparativos usam o modo de sincronização padrão do jogo. A repetição final usou o driver de áudio Dummy para eliminar interrupções de dispositivo no aplicativo silencioso. A referência foi coletada com WASAPI ocioso. Cada vista foi medida por quatro segundos e a travessia por quinze segundos.

## Antes e depois

| Perfil | Cena | FPS médio | Frame médio (ms) | p99 (ms) | Primitivas antes → depois | Draw calls antes → depois |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Ultra Leve | Floresta | 119,73 → 116,19 | 8,35 → 8,61 | 11,47 → 16,53 | 26.538 → 23.257 | 31,0 → 49,0 |
| Ultra Leve | Deserto | 120,23 → 120,22 | 8,32 → 8,32 | 9,37 → 9,30 | 17.262 → 14.395 | 30,0 → 33,0 |
| Ultra Leve | Transição | 116,22 → 120,23 | 8,60 → 8,32 | 20,03 → 9,34 | 19.837 → 15.884 | 33,0 → 43,0 |
| Ultra Leve | Travessia | 110,47 → 119,21 | 9,05 → 8,39 | 18,22 → 10,85 | 20.365 → 16.897 | 32,7 → 42,6 |
| Leve | Floresta | 117,92 → 120,23 | 8,48 → 8,32 | 17,07 → 9,14 | 56.134 → 54.853 | 56,0 → 75,0 |
| Leve | Deserto | 119,25 → 118,22 | 8,39 → 8,46 | 12,04 → 17,02 | 37.397 → 33.178 | 48,0 → 56,0 |
| Leve | Transição | 119,77 → 119,73 | 8,35 → 8,35 | 11,21 → 12,05 | 39.710 → 35.794 | 49,0 → 62,0 |
| Leve | Travessia | 117,73 → 120,14 | 8,49 → 8,32 | 15,88 → 9,46 | 43.524 → 39.302 | 53,5 → 67,7 |
| Equilibrado | Floresta | 114,72 → 119,96 | 8,72 → 8,34 | 16,75 → 9,42 | 246.408 → 189.362 | 180,0 → 210,0 |
| Equilibrado | Deserto | 117,22 → 119,96 | 8,53 → 8,34 | 14,80 → 9,44 | 155.404 → 129.896 | 164,0 → 174,0 |
| Equilibrado | Transição | 120,21 → 111,71 | 8,32 → 8,95 | 9,32 → 18,75 | 169.453 → 135.652 | 172,0 → 172,0 |
| Equilibrado | Travessia | 113,95 → 119,22 | 8,78 → 8,39 | 18,00 → 10,15 | 174.240 → 137.326 | 186,2 → 195,8 |

A nova vegetação reduziu o total de primitivas nas cenas da amostra e elevou os draw calls pela divisão entre formas. Na travessia Leve, por exemplo, as primitivas caíram cerca de 10%, enquanto os draw calls passaram de 53,5 a 67,7. Na transição do Equilibrado, o p99 foi 18,75 ms. Na vista de deserto do Leve, o p99 subiu de 12,04 para 17,02 ms na repetição final. A travessia dos três perfis encontrou colisão nas 76 amostras de cada execução.

## Custo por camada

Com VSync desativado, cada combinação foi medida por quatro segundos na mesma câmera. Esta série foi coletada com todos os lotes prontos antes do ajuste final do agendador de publicação, que preservou as malhas e as regras de visibilidade. Nas triplas, a ordem é **cena completa / só árvores e cactos / sem plantas**. Terreno e rochas aparecem nas três medições. As quantidades visíveis são estimadas pela distância do lote e pelo centro de cada instância no frustum. As estimativas excluem rochas e podem incluir plantas encobertas pelo terreno. [Camera3D](https://docs.godotengine.org/en/4.7/classes/class_camera3d.html)

| Perfil | Vista | FPS médio | Frame médio (ms) | Primitivas | Draw calls | Copas e secundárias estimadas na cena completa |
| --- | --- | --- | --- | --- | --- | ---: |
| Ultra Leve | Floresta | 649,83 / 653,84 / 704,88 | 1,54 / 1,53 / 1,42 | 23.257 / 18.279 / 11.352 | 49 / 35 / 15 | 24 + 60 |
| Ultra Leve | Deserto | 653,31 / 700,40 / 693,89 | 1,53 / 1,43 / 1,44 | 14.395 / 13.972 / 11.932 | 33 / 24 / 17 | 8 + 9 |
| Leve | Floresta | 584,67 / 445,42 / 568,62 | 1,71 / 2,25 / 1,76 | 54.853 / 42.483 / 27.672 | 75 / 58 / 30 | 41 + 110 |
| Leve | Deserto | 586,17 / 545,73 / 530,57 | 1,71 / 1,83 / 1,88 | 33.178 / 31.419 / 26.388 | 56 / 45 / 28 | 23 + 27 |
| Equilibrado | Floresta | 200,98 / 237,18 / 242,18 | 4,98 / 4,22 / 4,13 | 189.362 / 170.640 / 100.880 | 210 / 189 / 88 | 49 + 185 |
| Equilibrado | Deserto | 240,36 / 243,43 / 252,33 | 4,16 / 4,11 / 3,96 | 129.896 / 126.951 / 99.586 | 174 / 161 / 86 | 66 + 44 |

Na floresta Leve, árvores e cactos adicionaram 14.811 primitivas e 28 draw calls à cena sem plantas. A vegetação secundária adicionou outras 12.370 primitivas e 17 draw calls. Alguns tempos sem VSync inverteram a ordem esperada entre camadas, dentro da variação observada entre passagens curtas. Os números de primitivas e draw calls mostram o trabalho acrescentado por cada grupo. As diferenças de tempo são end-to-end e incluem o sistema operacional, o driver e a GPU integrada.

## Streaming e memória

| Perfil | RAM residente antes → depois | Maior tick de streaming antes → depois |
| --- | ---: | ---: |
| Ultra Leve | 274,8 → 275,9 MiB | 3,44 → 2,85 ms |
| Leve | 277,9 → 285,8 MiB | 4,70 → 6,46 ms |
| Equilibrado | 351,6 → 353,1 MiB | 4,31 → 8,40 ms |

A tabela de memória e streaming usa a rodada comparativa em movimento com VSync padrão, após o ajuste que usa o tempo restante do frame para publicar mais de um lote. A criação da primeira variante e a publicação de novos lotes contribuem para os picos de streaming. A comparação cobre sessões curtas a 720p e o pico de RAM residente. Memória gráfica compartilhada fica fora da medição.
