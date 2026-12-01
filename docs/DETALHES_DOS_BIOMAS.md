# Detalhes da floresta baixa e do deserto

| Bioma | Elementos | Variação do solo |
| --- | --- | --- |
| Floresta baixa | Samambaias de folhas arqueadas e grupos de cogumelos em bolsões úmidos junto aos bosques | Folhas caídas em tons de cobre, oliva e ocre sobre terra escura, entre manchas de grama e musgo |
| Deserto | Agaves azulados perto de afloramentos e cactos de palmas com frutos em áreas mais planas | Cascalho mineral e crostas claras em trechos compactos, alternando com areia ondulada |

Os elementos novos usam as células livres da vegetação secundária e obedecem a limites de inclinação, clima e distância da trilha. Cada família tem duas variantes e três níveis de detalhe. As malhas ficam em cache e as instâncias usam MultiMesh. A forma do terreno e os fluxos de seed dos elementos anteriores foram preservados.

Os dois materiais novos têm cor, relevo e mipmaps gerados em memória. A mistura consulta uma máscara independente em coordenadas globais, modulada pelo clima e pela inclinação. Os perfis Leve e Equilibrado misturam o detalhe em distâncias curtas. O Ultra Leve seleciona o substrato dominante com uma leitura de cor. A galeria do **F3** oferece prévias planas, relevo e aplicação em 3D.

## Capturas

Panoramas com seed 28491 e as poses de referência já usadas nos dois biomas. As capturas de detalhe aproximam a câmera da vegetação e da textura do solo.

- Floresta [antes](screenshots/nuvens_floresta.png) · [depois](screenshots/biomas_floresta.png) · [samambaias](screenshots/biomas_samambaias.png) · [cogumelos](screenshots/biomas_cogumelos.png)
- Deserto [antes](screenshots/nuvens_deserto.png) · [depois](screenshots/biomas_deserto.png) · [agaves](screenshots/biomas_agaves.png) · [cactos de palmas](screenshots/biomas_cacto_palmas.png)
- Transição [antes](screenshots/nuvens_transicao.png) · [depois](screenshots/biomas_transicao.png)

## Desempenho

Medição em 01/12/2026 com Godot 4.7.2 Compatibility, Intel UHD, OpenGL 3.3 e driver 32.0.101.7088. Perfil Leve a 1280 × 720, raio dois, sombras ligadas e seed 28491. A base é o commit cbf0a1d. O comando `./Medir.ps1 -Perfil Leve -Biomas -Capturar` aguarda a geração dos 11 materiais, mede o jogo e salva as capturas.

| Cena | FPS médio antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) | Instâncias antes → depois |
| --- | ---: | ---: | ---: | ---: | ---: |
| Floresta | 120,22 → 120,06 | 8,32 → 8,33 | 8,86 → 8,80 | 9,50 → 9,00 | 9.418 → 9.705 |
| Deserto | 118,21 → 120,11 | 8,46 → 8,33 | 9,29 → 8,85 | 15,57 → 9,21 | 8.732 → 8.990 |
| Transição | 119,97 → 120,12 | 8,34 → 8,33 | 8,99 → 8,80 | 9,53 → 9,10 | 8.271 → 8.607 |
| Travessia de 128 m | 119,54 → 119,01 | 8,37 → 8,40 | 9,14 → 9,13 | 10,57 → 12,95 | 8.759 → 9.000 |

No deserto, as chamadas de desenho passaram de 82 para 95, e as primitivas de 69.663 para 83.146, incluindo sombras. A travessia teve colisão nas 76 amostras. Seu maior quadro passou de 17,57 para 28,53 ms. O pico de RAM residente passou de 359,2 para 370,4 MiB. No total de 60 chunks, o tempo médio de geração observado nas duas execuções passou de 49,05 para 97,46 ms. Os tempos de geração e quadro variam com o agendamento e a carga da máquina. O banco completo de materiais levou 6,40 s em segundo plano.

A suíte `./Testar.ps1 -Grafico` passou em 49,60 s. As verificações incluem distribuição em cinco seeds, apoio no terreno, bordas dos chunks, texturas distintas com mipmaps e prévia dos dois substratos na galeria.

A repetição com o mesmo comando da base (`./Medir.ps1 -Perfil Leve`) registrou 117,08 FPS na travessia, p99 de 15,17 ms e pico de 36,38 ms. A geração marcou 101,96 ms por chunk e o pico de RAM foi 350,6 MiB.
