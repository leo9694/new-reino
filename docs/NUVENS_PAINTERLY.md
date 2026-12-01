# Nuvens painterly

O céu tem bancos alongados, grupos arredondados e nuvens com topos mais altos. O fundo passa do azul do zênite para tons mais claros junto às serras. Um halo discreto acompanha a direção da luz solar, que também orienta a leitura de luz nas nuvens. Perto do horizonte, as formas ficam mais frias e suaves.

O gerador traça o perfil das nuvens por união de elipses com uma distorção suave. A altura aparente e as inclinações são calculadas antes da renderização. As oito variantes ocupam um atlas RGBA de 512 × 256 com mipmaps. A malha de nuvens usa 64 quads, cada um com escala, direção e variante próprias. O céu e a camada de nuvens usam materiais separados, com duas chamadas de desenho no total.

A cada quadro, o vento integra o deslocamento angular do campo inteiro. Rajadas alteram a velocidade do conjunto e flexionam discretamente o topo de cada nuvem. A cúpula acompanha a câmera, e as nuvens se dissolvem junto ao horizonte conforme circulam ao redor do mundo.

## Comparativos

Capturas na seed 28491, com os enquadramentos da versão anterior. No par de movimento, a câmera fica fixa por 12 segundos.

- Floresta [antes](screenshots/ceu_floresta.png) · [depois](screenshots/nuvens_floresta.png)
- Deserto [antes](screenshots/ceu_deserto.png) · [depois](screenshots/nuvens_deserto.png)
- Transição [antes](screenshots/ceu_transicao.png) · [depois](screenshots/nuvens_transicao.png)
- Movimento [primeira captura](screenshots/nuvens_movimento_1.png) · [12 segundos depois](screenshots/nuvens_movimento_2.png)

## Benchmark

Medição em 01/12/2026 com Godot 4.7.2 Compatibility, Intel UHD, OpenGL 3.3 e driver 32.0.101.7088. Perfil Leve a 1280 × 720, raio dois, sombras ativadas e seed 28491. A base é a medição registrada no commit c6dcb8f. Use `./Medir.ps1 -Perfil Leve -Ceu -Capturar` para reproduzir.

| Cena | FPS médio antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 119,75 → 120,23 | 8,35 → 8,32 | 10,36 → 9,01 | 12,19 → 9,55 |
| Deserto | 119,66 → 116,73 | 8,36 → 8,57 | 9,05 → 10,31 | 11,88 → 16,48 |
| Transição | 119,06 → 120,06 | 8,40 → 8,33 | 10,99 → 9,11 | 12,44 → 9,76 |
| Travessia de 128 m | 119,52 → 116,61 | 8,37 → 8,58 | 10,62 → 10,28 | 12,39 → 16,37 |

Durante a travessia, o maior quadro passou de 28,64 para 25,35 ms. A colisão esteve disponível nas 76 amostras. O total de chunks gerados foi 60 e o tempo médio de geração por chunk passou de 101,78 para 102,37 ms. O pico de RAM residente passou de 356,1 para 348,7 MiB. Os tempos são do jogo completo e variam entre execuções.

A suíte completa com `./Testar.ps1 -Grafico` passou em 31,56 s. O teste gráfico confere os mipmaps do atlas, o deslocamento do campo de nuvens e a posição da cúpula durante a navegação.
