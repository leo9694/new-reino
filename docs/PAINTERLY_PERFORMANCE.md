# Painterly Fantasy — desempenho do Marco A

Medição de 01/12/2026 na Godot 4.7.2 Standard, Compatibility e OpenGL 3.3, Intel Core i5-1235U e Intel UHD com driver 32.0.101.7088. Perfil Leve, resolução interna e janela de 1280 × 720, áudio Dummy, seed 28491 e sombras híbridas em ambas as versões. A referência é `fbd34d9`. As câmeras, a geometria do mundo e a rota de 128 m foram preservadas. As vistas estáticas duraram quatro segundos e a rota, quinze.

## Referência e versão painterly

| Cena | FPS médio | Frame médio (ms) | p95 (ms) | p99 (ms) | Draw calls | Primitivas |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Floresta baixa | 116,66 → 120,11 | 8,57 → 8,33 | 11,66 → 8,79 | 16,01 → 9,07 | 98,0 → 98,0 | 77.054 → 77.054 |
| Deserto | 119,16 → 120,14 | 8,39 → 8,32 | 8,86 → 8,98 | 13,04 → 9,37 | 72,0 → 72,0 | 45.384 → 45.384 |
| Transição | 119,33 → 119,97 | 8,38 → 8,34 | 8,98 → 8,93 | 10,57 → 9,35 | 80,0 → 80,0 | 46.628 → 46.628 |
| Travessia | 119,68 → 120,15 | 8,36 → 8,32 | 8,78 → 8,93 | 10,09 → 9,24 | 85,6 → 85,7 | 51.496 → 51.765 |

Primitivas são as informadas pelo renderizador, incluindo os passes e o HUD. Na travessia, as duas execuções encontraram colisão nas 76 consultas, e o maior frame passou de 20,02 para 12,59 ms nesta rodada. O pico residente passou de 295,0 para 329,0 MiB. A coleta nova incluiu amostras sem VSync e a geração da galeria de cinco seeds. O maior tick de streaming passou de 12,76 para 7,80 ms, e a maior fatia de construção, de 2,92 para 2,62 ms. A média ativa de construção por chunk foi 60,94 → 32,46 ms nesta rodada. Os tempos de construção variam com a carga da máquina. O algoritmo de geometria e colocação foi preservado.

## Comparação das duas renderizações na mesma cena

As janelas abaixo duraram três segundos por modo com VSync desativado e a mesma posição de câmera. Os tempos CPU e GPU são os do viewport reportados pela Godot em milissegundos, amostrados a cada 0,2 s. A CPU do viewport cobre a renderização e deixa o streaming e outros subsistemas fora. O tempo de frame é de ponta a ponta. [RenderingServer](https://docs.godotengine.org/en/4.7/classes/class_renderingserver.html#class-renderingserver-method-viewport-get-measured-render-time-cpu)

| Cena | Modo | FPS médio | Frame médio | p95 | p99 | CPU viewport | GPU viewport |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Floresta | Original | 428,05 | 2,34 | 5,13 | 6,70 | 1,494 | 1,662 |
| Floresta | Painterly | 454,64 | 2,20 | 5,36 | 6,64 | 1,582 | 1,687 |
| Deserto | Original | 466,25 | 2,14 | 5,31 | 6,25 | 1,808 | 1,893 |
| Deserto | Painterly | 496,89 | 2,01 | 4,20 | 5,66 | 0,960 | 1,240 |
| Transição | Original | 497,22 | 2,01 | 4,70 | 5,90 | 1,307 | 1,350 |
| Transição | Painterly | 551,00 | 1,81 | 3,09 | 4,30 | 0,979 | 0,970 |

Na floresta estacionária, a pintura aumentou em 0,025 ms o tempo de GPU medido e em 0,088 ms o de CPU do viewport. O número de primitivas e draw calls foi idêntico para os dois modos nas três vistas. As variações entre passagens curtas impedem atribuir as diferenças de FPS ao shader sozinho. Estas medições sustentam as metas de 60 e 90 FPS no trecho testado no perfil Leve.

## Evidência visual e repetição

- Floresta baixa [antes](screenshots/painterly_antes_floresta.png) · [depois](screenshots/painterly_depois_floresta.png)
- Deserto [antes](screenshots/painterly_antes_deserto.png) · [depois](screenshots/painterly_depois_deserto.png)
- Transição [antes](screenshots/painterly_antes_transicao.png) · [depois](screenshots/painterly_depois_transicao.png)
- [Galeria de cinco seeds](screenshots/painterly_seeds.png). Colunas da esquerda para a direita nas seeds 0, 1, −42, 28491 e 2147483647. Floresta acima e deserto abaixo. A galeria usa raio de um chunk para preparar cada vista rapidamente.

Execute `.\Medir.ps1 -Perfil Leve -Pintura -Capturar` para repetir o comparativo, a instrumentação de viewport e as capturas. Os resultados a 720p e as sessões curtas descrevem a máquina local.
