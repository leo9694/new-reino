# Céu painterly animado

As nuvens têm volumes em creme nas partes iluminadas, sombras frias e uma segunda camada de pinceladas altas e finas. Os contornos perdem contraste perto do horizonte para manter a leitura das serras.

O campo de nuvens usa a seed do mundo para variar posição, altitude, tamanho e orientação. Cada nuvem tem uma superfície tridimensional fechada, amostrada a partir da união suave de lóbulos elipsoidais. A camada baixa tem massas mais densas. A alta tem formas alongadas, menos triângulos e maior mistura com a cor do céu.

A cúpula do fundo acompanha a posição da câmera. Os volumes ficam em uma malha indexada separada, com profundidade e orientação no espaço do mundo. As duas camadas têm ventos diferentes, com rajadas suaves e deformação discreta. A simulação usa tempo de execução, seed e coordenadas do mundo. A câmera escolhe a cópia periódica mais próxima do campo de 7,6 km, com transição entre cópias depois da faixa visível. A origem lógica é reduzida em inteiros antes de ir para o shader, incluindo em chunks negativos. A iluminação do terreno continua usando a configuração do ambiente.

## Nuvens com volume

O shader lê uma textura procedural R8 de 32 × 32 × 32 em coordenadas locais. O pigmento varia em três eixos e acompanha a nuvem com o vento. A luz usa as normais da superfície, com sombras frias na base e tons claros nas faces voltadas para o sol. As nuvens distantes dissolvem na cor atmosférica. A textura é compartilhada e o shader faz uma leitura por fragmento, sem ray marching. As formas fechadas têm 728 triângulos na camada baixa e 240 na alta.

- [Antes, com planos pintados](screenshots/nuvens_volume_antes.png) · [Depois, com volumes](screenshots/nuvens_volume_depois.png)
- [Vista por baixo](screenshots/nuvens_volume_base.png) · [Vista em altitude](screenshots/nuvens_volume_altitude.png)

O teste headless verificou o fechamento e o sentido das faces das 16 variantes de malha e a variação da textura entre fatias. A suíte `Testar.ps1 -Grafico` passou em 133,41 s, com a textura 3D e a independência da câmera verificadas no renderizador.

### Benchmark dos volumes

Base `3ddc343`, Godot 4.7.2 Compatibility, Intel UHD OpenGL 3.3 (32.0.101.7088), Core i5-1235U e Windows 11. Perfil Leve, seed 28491, 1280 × 720, raio dois e sombras ativas. Uma execução de `Medir.ps1 -Perfil Leve -Ceu` por versão, com captura também habilitada na base.

| Vista | FPS antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 105,11 → 120,21 | 9,51 → 8,32 | 16,16 → 8,87 | 20,08 → 9,07 |
| Deserto | 114,47 → 118,95 | 8,74 → 8,41 | 12,60 → 8,95 | 16,79 → 13,04 |
| Transição | 110,46 → 112,96 | 9,05 → 8,85 | 15,08 → 13,54 | 17,12 → 19,75 |
| Travessia de 128 m | 105,63 → 100,65 | 9,47 → 9,94 | 15,97 → 16,99 | 23,84 → 19,81 |

As vistas fixas ganharam cerca de 32.100 primitivas, com as mesmas chamadas de desenho. A RAM de pico passou de 423,2 para 404,2 MiB. A geração média dos 60 chunks passou de 155,95 para 113,93 ms. O benchmark mede a cena completa e manteve colisão nas 76 amostras da travessia.

## Primeira versão do vento no espaço do mundo

Na seed 28491, a câmera fixa mostra as nuvens atravessando a paisagem, com paralaxe entre camadas. A última captura inclina a câmera para cima.

- [Campo anterior, centrado na câmera](screenshots/vento_mundo_antes.png)
- [Campo novo](screenshots/vento_mundo_depois.png) · [12 segundos depois](screenshots/vento_mundo_12s.png) · [Vista para cima](screenshots/vento_mundo_zenite.png)

O teste gráfico verifica a textura com mipmaps, a velocidade relativa das duas camadas e o estado do campo após mover, girar e recentrar a câmera. A suíte completa passou em 126,57 s.

### Benchmark do vento no mundo

Comparação com `04f3d79` em Godot 4.7.2 Compatibility no Windows 11, Core i5-1235U e Intel UHD OpenGL 3.3 (32.0.101.7088). Perfil Leve, 1280 × 720, raio dois, sombras ativas e seed 28491. Uma medição por versão com `Medir.ps1 -Perfil Leve -Ceu`. Na base, `-Capturar` também estava ativo.

| Vista | FPS antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 114,64 → 99,94 | 8,72 → 10,01 | 12,42 → 16,98 | 16,87 → 19,31 |
| Deserto | 111,17 → 101,23 | 8,99 → 9,88 | 15,74 → 17,03 | 16,93 → 18,66 |
| Transição | 106,37 → 119,89 | 9,40 → 8,34 | 16,21 → 9,20 | 17,47 → 9,92 |
| Travessia de 128 m | 112,09 → 106,48 | 8,92 → 9,39 | 13,64 → 15,66 | 18,50 → 19,00 |

Na travessia, o pico residente foi de 410,3 → 400,8 MiB e o tempo médio de geração dos 60 chunks foi de 155,79 → 88,30 ms. Houve colisão nas 76 amostras de cada execução. Os quadros medem a cena toda.

## Capturas da primeira versão

A seed 28491 e os enquadramentos de referência são os mesmos nas três vistas. O par de movimento usa uma câmera fixa, inclinada para o céu, com 12 segundos de intervalo.

- Floresta [antes](screenshots/horizonte_floresta.png) · [depois](screenshots/ceu_floresta.png)
- Deserto [antes](screenshots/horizonte_deserto.png) · [depois](screenshots/ceu_deserto.png)
- Transição [antes](screenshots/horizonte_transicao.png) · [depois](screenshots/ceu_transicao.png)
- Movimento [primeira captura](screenshots/ceu_movimento_1.png) · [12 segundos depois](screenshots/ceu_movimento_2.png)

## Benchmark da primeira versão

Medição em 01/12/2026 na Godot 4.7.2, Compatibility, Intel UHD com OpenGL 3.3 e driver 32.0.101.7088. Perfil Leve a 1280 × 720, raio dois e sombras ativadas. Base no commit 3959d8e. O comparativo usa `./Medir.ps1 -Perfil Leve` na base e `./Medir.ps1 -Perfil Leve -Ceu -Capturar` na revisão. Os tempos variam entre execuções.

| Cena | FPS médio antes → depois | Quadro médio (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 118,96 → 119,75 | 8,41 → 8,35 | 16,10 → 12,19 |
| Deserto | 118,72 → 119,66 | 8,42 → 8,36 | 15,25 → 11,88 |
| Transição | 116,75 → 119,06 | 8,57 → 8,40 | 16,53 → 12,44 |
| Travessia de 128 m | 119,15 → 119,52 | 8,39 → 8,37 | 11,56 → 12,39 |

Nas vistas fixas, a cúpula acrescenta uma chamada de desenho e cerca de 1.088 triângulos. O pico de RAM residente passou de 348,6 a 356,1 MiB. Na travessia, o maior tempo de quadro passou de 22,02 a 28,64 ms, com colisão disponível nas 76 amostras em ambas as versões.

A suíte completa e o teste gráfico passaram com zero falhas em 44,48 s. O teste gráfico verifica a textura com mipmaps, o deslocamento das nuvens e a posição da cúpula durante a navegação.
