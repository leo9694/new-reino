# Horizonte regional e contornos arredondados

As pedras ganharam bisel na malha, topo arredondado e normais suavizadas. As formações altas mantêm a inclinação e a silhueta alongada. As copas e arbustos receberam contornos discretamente mais suaves com a mesma quantidade de faces. Os materiais pintados e a paleta foram preservados.

O céu procedural desenha nuvens. A paisagem distante é uma malha visual que consulta o mesmo campo de altura e clima dos chunks nas coordenadas lógicas do mundo. A primeira borda coincide com a grade de terreno de 2 m. A resolução diminui em anéis costurados conforme a distância. A cor usa inclinação aproximada, altitude, clima e perspectiva atmosférica. A malha é preparada em segundo plano ao mudar de região e publicada em uma chamada de desenho, sem colisão ou sombras próprias.

A versão usa as seeds, as posições dos objetos e o relevo da paisagem existentes. No horizonte, floresta e deserto variam conforme o terreno ao redor, com serras azuladas e planos intermediários mais suaves.

## Capturas no perfil Leve

- Floresta [antes](screenshots/materiais_1_1_floresta.png) · [depois](screenshots/horizonte_floresta.png)
- Deserto [antes](screenshots/materiais_1_1_deserto.png) · [depois](screenshots/horizonte_deserto.png)
- Transição [antes](screenshots/materiais_1_1_transicao.png) · [depois](screenshots/horizonte_transicao.png)
- [Vista junto à trilha](screenshots/horizonte_trilha.png)

## Validação e benchmark

Medição em 01/12/2026 na Godot 4.7.2, Compatibility, Intel UHD, perfil Leve a 1280 × 720, seed 28491, raio dois e sombras híbridas. Na revisão, o comando também gerou capturas. A base é o commit f473b7a.

| Vista | FPS médio antes → depois | Quadro médio (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 109,74 → 118,14 | 9,11 → 8,46 | 17,28 → 16,19 |
| Deserto | 119,71 → 119,07 | 8,35 → 8,40 | 9,32 → 13,23 |
| Transição | 117,20 → 119,90 | 8,53 → 8,34 | 16,66 → 9,88 |
| Travessia de 128 m | 116,42 → 119,01 | 8,59 → 8,40 | 16,34 → 12,43 |

A travessia manteve colisão nas 76 amostras. O maior quadro passou de 25,38 para 20,22 ms. O pico residente foi de 342,5 → 358,7 MiB. Na vista fixa da floresta, o horizonte e os biséis levaram o total de 115.666 a 128.505 primitivas e de 102 a 103 chamadas. Os tempos variam entre execuções. A suíte `./Testar.ps1 -Grafico` passou sem falhas, incluindo a costura da malha distante em três raios e o enquadramento em janela. Reproduza com `./Medir.ps1 -Perfil Leve -Paisagem -Capturar`.
