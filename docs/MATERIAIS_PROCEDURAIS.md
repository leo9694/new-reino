# Procedural Material Generator 1.0

A biblioteca dá ao chão, às pedras e às árvores um acabamento painterly próprio para a floresta baixa e para o deserto. O renderizador conserva a geometria, a colisão, as posições dos elementos naturais e os fluxos de seed existentes. O comparativo parte do commit `1d50564`. [Referência artística](reference/painterly-fantasy.png)

## Receitas

| Material | Detalhe visível |
| --- | --- |
| Grama | Manchas de verde quente e frio com pequenos traços de lâmina |
| Musgo | Almofadas agrupadas com granulação celular em áreas úmidas |
| Terra | Sedimento ocre, irregularidades pequenas e pedrinhas |
| Areia | Ondulações mascaradas de orientação oblíqua e variação mineral |
| Rocha | Placas acinzentadas e azuladas separadas por fraturas suaves |
| Casca | Fissuras interrompidas e placas de madeira com projeção cilíndrica |
| Folhagem | Sobreposição de pequenos traços de folhas e massas tonais |
| Vegetação seca | Traços curtos e palha em gradações de ocre |
| Cacto | Pele verde acinzentada com grãos pequenos próximos dos poros |

O gerador combina Simplex, fBm, deformação de domínio, máscaras e traços de pincel. Voronoi entra nas receitas com granulação celular. O mapa de altura e seus gradientes usam vizinhos periódicos. O renderer preserva mipmaps separados por camada. A mistura das normais de geometria e textura e o casamento da cor da grama com seu solo seguem os princípios documentados nas notas oficiais. [Origins](https://www.nomanssky.com/origins-update/) · [Foundation](https://www.nomanssky.com/foundation-update/)

## Integração e cache

- Geração, receitas e paletas são módulos separados. A thread de preparação produz imagens e o renderizador publica os recursos na thread principal. Os chunks reutilizam o mesmo banco de texturas.
- No Leve e Equilibrado, o banco usa 256 × 256. No Ultra Leve, usa 128 × 128, uma camada dominante com influência reduzida e pigmento por vértice à distância. O laboratório oferece 512 × 512 na prévia de uma receita. Ao aplicar, a imagem é ajustada às resoluções dos bancos compartilhados.
- O cache das prévias tem limite configurável de 1 a 32 MiB. As amostras menos recentes são descartadas. As texturas compartilhadas em uso e o rascunho aberto têm orçamentos separados. As duas resoluções de cor e relevo ocupam cerca de 5,63 MiB nominais em RGB8 com mipmaps, sujeitos ao armazenamento do driver. O rascunho aberto usa memória temporária. Uma camada aplicada permanece em uso até encerrar a sessão.
- Umidade, altitude, inclinação, trilhas e clima controlam as máscaras ambientais. A mistura mantém as bordas dos chunks contínuas. A distância reduz o detalhe das normais, e as faces inclinadas de rocha usam projeção triplanar seletiva. A escala avança em quartos para conservar o período nas bordas.
- Tronco e copa têm identificadores distintos na mesma malha instanciada. A casca tem textura própria, e a folhagem combina manchas e traços com o pigmento existente. As listras angulares da madeira foram removidas da pintura por vértice.

## Laboratório

Abra **F1 → Materiais**. Selecione uma receita e veja **Cor**, **Altura** ou **Normais** junto da prévia em esfera, placa ou cilindro. Ajuste seed, escala, intensidade dos detalhes, resolução e tinta. **Regenerar prévia** cria um rascunho. **Aplicar ao mundo** substitui apenas a camada escolhida durante a sessão. O seletor de comparação alterna o acabamento atual e o anterior na mesma câmera.

A primeira rodada apresentou veios claros demais na grama de perto. A revisão reduziu a deformação do padrão, suavizou a paleta e favoreceu traços curtos para separar as manchas das lâminas.

| Vista | Antes | Depois |
| --- | --- | --- |
| Floresta | [Antes](screenshots/materiais_antes_floresta.png) | [Depois](screenshots/materiais_depois_floresta.png) |
| Deserto | [Antes](screenshots/materiais_antes_deserto.png) | [Depois](screenshots/materiais_depois_deserto.png) |
| Transição | [Antes](screenshots/materiais_antes_transicao.png) | [Depois](screenshots/materiais_depois_transicao.png) |
| Trilha | [Antes](screenshots/campos_trilha.png) | [Depois](screenshots/materiais_trilha.png) |

[Galeria no laboratório](screenshots/materiais_galeria.png) · [Nove amostras de cor](screenshots/materiais_amostras.png)

## Benchmarks

Medição de 01/12/2026 em Windows 11, Intel Core i5-1235U, Intel UHD com OpenGL 3.3.0 (32.0.101.7088) e Godot 4.7.2 Standard em Compatibility. Perfil Leve, 1280 × 720 no viewport e na janela, sombras híbridas, seed 28491 e raio de dois chunks. Quatro segundos por vista e quinze segundos na travessia de 128 m.

| Vista | FPS médio antes → depois | Quadro médio (ms) | p95 (ms) | p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| Floresta | 120,04 → 118,85 | 8,33 → 8,41 | 9,06 → 9,00 | 12,13 → 12,69 |
| Deserto | 119,60 → 118,83 | 8,36 → 8,42 | 10,02 → 9,74 | 11,65 → 15,82 |
| Transição | 119,04 → 119,81 | 8,40 → 8,35 | 11,27 → 8,91 | 13,65 → 11,95 |
| Travessia | 118,88 → 119,54 | 8,41 → 8,37 | 11,35 → 8,97 | 13,19 → 11,73 |

A preparação inicial das nove receitas e a publicação dos bancos levaram 4,82 s nessa rodada. O pico residente do processo passou de 328,4 para 383,6 MiB. A segunda execução inclui o banco novo, as fases de materiais e capturas da galeria. O maior quadro da travessia foi de 17,95 → 17,81 ms, com uma queda pontual abaixo de 60 FPS. A colisão do terreno respondeu às 76 amostras nas duas versões.

### Custo da composição

Mesma câmera na transição, VSync desligado e três segundos por configuração. As fases acrescentam mistura, micro-normais e projeção triplanar seletiva à biblioteca gerada. A GPU reporta o tempo do viewport inteiro.

| Configuração | Quadro médio (ms) | GPU do viewport (ms) | p99 (ms) |
| --- | ---: | ---: | ---: |
| Acabamento anterior | 2,52 | 1,648 | 5,32 |
| Biblioteca com camada dominante | 2,48 | 1,576 | 5,39 |
| Biblioteca com mistura | 2,63 | 1,512 | 5,44 |
| Mistura e normais | 2,55 | 1,493 | 5,18 |
| Mistura, normais e triplanar | 2,59 | 1,667 | 5,29 |

O triplanar acrescentou 0,17 ms de GPU na comparação com a fase anterior. As diferenças menores entre mistura e normais ficaram dentro da variação das amostras. A cobertura de encostas perto da câmera afeta esse custo.

`./Testar.ps1 -Grafico` passou em 35,77 s com zero falhas. A suíte cobre o determinismo das receitas, a continuidade das bordas, os mipmaps, a troca entre mapas, a publicação de uma prévia e o banco de 128 no Ultra Leve. Reproduza com `./Medir.ps1 -Perfil Leve -Materiais -Capturar`.
