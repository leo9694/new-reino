# Arquitetura

| Área | Responsabilidade |
| --- | --- |
| `core/` | Versão do algoritmo, derivação de seeds, funções matemáticas e parâmetros padrão |
| `procedural/noise/` e `procedural/terrain/` | Configuração de ruído e amostragem contínua de altura e cor em coordenadas globais |
| `procedural/geometry/` | Geração incremental de arrays de vértices, normais, índices e alturas de colisão |
| `rendering/` | Paleta por altitude e inclinação, céu, iluminação e névoa |
| `scenes/` | Cena principal e publicação de geometria e colisão |
| `controllers/` e `debug/` | Exploração em primeira pessoa e laboratório de parâmetros |
| `tests/` e `benchmarks/` | Verificações headless e medições com renderização gráfica |

O laboratório emite uma configuração para a cena. A cena cria um novo amostrador e preenche as linhas da grade ao longo dos frames. A pintura segue o mesmo orçamento aproximado de 2 ms por frame. A última etapa cria um `ArrayMesh` e um `HeightMapShape3D`, e faz a troca na thread principal. Durante a regeneração, a versão anterior permanece explorável até a troca. Uma nova solicitação substitui o trabalho pendente. A topologia e o material são reutilizados em memória.

A grade amostra um anel adicional ao redor da área visível para calcular normais. Cada posição e normal de borda usa as mesmas coordenadas globais, o que permite gerar áreas contíguas independentemente. A cena carrega uma única área finita. Os testes de borda exercitam o gerador com duas grades adjacentes.

A Godot 4.7.2 é fixada nos scripts para manter a referência de reprodução e de desempenho. A cena usa OpenGL por Compatibility. [ArrayMesh](https://docs.godotengine.org/en/4.7/classes/class_arraymesh.html) · [HeightMapShape3D](https://docs.godotengine.org/en/4.7/classes/class_heightmapshape3d.html) · [Renderizadores](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)
