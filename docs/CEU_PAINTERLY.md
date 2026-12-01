# Céu painterly animado

As nuvens têm volumes em creme nas partes iluminadas, sombras frias e uma segunda camada de pinceladas altas e finas. Os contornos perdem contraste perto do horizonte para manter a leitura das serras.

O céu usa uma textura RGB de 384 × 384 gerada em memória e reutilizada. A geração usa ruído fractal com distorção de domínio e mistura periódica nas bordas. Os canais guardam cobertura, luz na borda voltada para o sol e espessura. O shader lê a textura com mipmaps em cada uma das duas camadas. Um vento predominante com rajadas periódicas altera as velocidades e deforma suavemente a camada principal.

A cúpula acompanha a câmera e é desenhada atrás do terreno. A iluminação continua usando a configuração do ambiente. Separar a cúpula do recurso Sky evita invalidar o cubemap de radiância ao atualizar o vento. [Documentação de shaders de céu da Godot](https://docs.godotengine.org/en/4.4/tutorials/shaders/shader_reference/sky_shader.html)

## Capturas

A seed 28491 e os enquadramentos de referência são os mesmos nas três vistas. O par de movimento usa uma câmera fixa, inclinada para o céu, com 12 segundos de intervalo.

- Floresta [antes](screenshots/horizonte_floresta.png) · [depois](screenshots/ceu_floresta.png)
- Deserto [antes](screenshots/horizonte_deserto.png) · [depois](screenshots/ceu_deserto.png)
- Transição [antes](screenshots/horizonte_transicao.png) · [depois](screenshots/ceu_transicao.png)
- Movimento [primeira captura](screenshots/ceu_movimento_1.png) · [12 segundos depois](screenshots/ceu_movimento_2.png)

## Benchmark

Medição em 01/12/2026 na Godot 4.7.2, Compatibility, Intel UHD com OpenGL 3.3 e driver 32.0.101.7088. Perfil Leve a 1280 × 720, raio dois e sombras ativadas. Base no commit 3959d8e. O comparativo usa `./Medir.ps1 -Perfil Leve` na base e `./Medir.ps1 -Perfil Leve -Ceu -Capturar` na revisão. Os tempos variam entre execuções.

| Cena | FPS médio antes → depois | Quadro médio (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 118,96 → 119,75 | 8,41 → 8,35 | 16,10 → 12,19 |
| Deserto | 118,72 → 119,66 | 8,42 → 8,36 | 15,25 → 11,88 |
| Transição | 116,75 → 119,06 | 8,57 → 8,40 | 16,53 → 12,44 |
| Travessia de 128 m | 119,15 → 119,52 | 8,39 → 8,37 | 11,56 → 12,39 |

Nas vistas fixas, a cúpula acrescenta uma chamada de desenho e cerca de 1.088 triângulos. O pico de RAM residente passou de 348,6 a 356,1 MiB. Na travessia, o maior tempo de quadro passou de 22,02 a 28,64 ms, com colisão disponível nas 76 amostras em ambas as versões.

A suíte completa e o teste gráfico passaram com zero falhas em 44,48 s. O teste gráfico verifica a textura com mipmaps, o deslocamento das nuvens e a posição da cúpula durante a navegação.
