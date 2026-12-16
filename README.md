<h1 align="center">Procedural World Engine</h1>
<p align="center">Um mundo de fantasia em 3D onde o relevo conduz a água e a água influencia a vida vegetal.</p>

![Cristais e cogumelos ao entardecer na Floresta Luminescente](docs/screenshots/showcase/banner/crystal-grove.webp)

<p align="center"><code>Godot 4.7.2</code> <code>GDScript</code> <code>Procedural Generation</code> <code>3D</code> <code>Em desenvolvimento</code></p>

O **Procedural World Engine** é um motor de geração e simulação de mundos 3D desenvolvido em Godot e GDScript. A partir de uma seed, ele combina altitude, temperatura e umidade para distribuir **12 biomas** e suas zonas de transição em um mundo de **64 × 64 km** por padrão. Conforme o jogador explora, o motor constrói o terreno em blocos e gera rochas, cristais, plantas e texturas por código. O relevo traça o caminho dos rios e determina onde a água se acumula. A cada ciclo de dia e noite, o relógio do mundo coordena o clima regional, as estações e a simulação da água, do solo e da flora. A chuva, a evaporação e os nutrientes disponíveis influenciam quais plantas germinam, crescem e se reproduzem. Cada uma das **1.000 espécies** tem um genoma procedural que orienta sua forma e sua adaptação ao ambiente.

[Explorar os biomas](#galeria-dos-12-biomas) · [Ver a arquitetura](#arquitetura) · [Executar o projeto](#como-executar) · [Consultar os testes](#testes)

## Destaques visuais

### Floresta Luminescente · 23h

[![Cristais violetas na encosta e silhuetas das árvores sobre o vale à noite](docs/screenshots/showcase/featured/crystal-ridge-night.webp)](docs/screenshots/showcase/featured/crystal-ridge-night.webp)

Na encosta, a luz dos cristais desenha uma trilha entre as árvores. Mais perto do chão, a grama brilha em tons de azul e verde.

**Abra os destaques em 4K** clicando nas imagens. Todas as cenas foram renderizadas no jogo, com o perfil Alto, Compatibility e a seed `-1252060816`.

| 12h · Cristais à luz do dia | 23h · Emissão noturna |
| :---: | :---: |
| [![12h · Cristais à luz do dia](docs/screenshots/showcase/featured/luminescent-forest-day.webp)](docs/screenshots/showcase/featured/luminescent-forest-day.webp) | [![23h · Emissão noturna](docs/screenshots/showcase/featured/luminescent-forest-night.webp)](docs/screenshots/showcase/featured/luminescent-forest-night.webp) |

A posição, a orientação e o campo de visão permanecem iguais entre as duas fotos. À noite, os cristais continuam legíveis e os pontos de luz da grama revelam a inclinação da encosta.

[![Cogumelos violeta e folhas luminosas vistos de perto durante a noite](docs/screenshots/showcase/featured/glowing-mushrooms.webp)](docs/screenshots/showcase/featured/glowing-mushrooms.webp)

### Pântano Ancestral

| Névoa sobre o lago | Raízes expostas na margem |
| :---: | :---: |
| [![Névoa sobre o lago](docs/screenshots/showcase/featured/ancestral-swamp-lake.webp)](docs/screenshots/showcase/featured/ancestral-swamp-lake.webp) | [![Raízes expostas na margem](docs/screenshots/showcase/featured/ancestral-swamp-roots.webp)](docs/screenshots/showcase/featured/ancestral-swamp-roots.webp) |

Na vista ampla, a névoa separa as ilhas de vegetação. A 1,65 m do solo, aparecem as raízes que se abrem sobre a margem e as plantas que ocupam os espaços entre elas.

### Floresta dos Titãs

| Do chão até as copas | Sobre o dossel |
| :---: | :---: |
| [![Do chão até as copas](docs/screenshots/showcase/featured/titan-forest-ground.webp)](docs/screenshots/showcase/featured/titan-forest-ground.webp) | [![Sobre o dossel](docs/screenshots/showcase/featured/titan-forest-canopy.webp)](docs/screenshots/showcase/featured/titan-forest-canopy.webp) |

As flores junto ao tronco dão a escala da primeira cena. Na segunda, a câmera sobe cerca de 72 m para mostrar como as copas se sobrepõem no vale.

## Galeria dos 12 biomas

Cada miniatura abre uma captura em Full HD. A Floresta Luminescente aparece à noite, seguida pelos demais biomas na ordem do [atlas regional](procedural/biomes/regional_biome_atlas.gd).

| [![Floresta Luminescente · 23h](docs/screenshots/showcase/biomes/luminescent-forest-thumb.webp)](docs/screenshots/showcase/biomes/luminescent-forest.webp)<br>**Floresta Luminescente · 23h** | [![Floresta Baixa](docs/screenshots/showcase/biomes/lowland-forest-thumb.webp)](docs/screenshots/showcase/biomes/lowland-forest.webp)<br>**Floresta Baixa** | [![Grande Deserto](docs/screenshots/showcase/biomes/great-desert-thumb.webp)](docs/screenshots/showcase/biomes/great-desert.webp)<br>**Grande Deserto** |
| :---: | :---: | :---: |
| [![Floresta Equatorial](docs/screenshots/showcase/biomes/equatorial-forest-thumb.webp)](docs/screenshots/showcase/biomes/equatorial-forest.webp)<br>**Floresta Equatorial** | [![Floresta Tropical](docs/screenshots/showcase/biomes/tropical-forest-thumb.webp)](docs/screenshots/showcase/biomes/tropical-forest.webp)<br>**Floresta Tropical** | [![Floresta dos Titãs](docs/screenshots/showcase/biomes/titan-forest-thumb.webp)](docs/screenshots/showcase/biomes/titan-forest.webp)<br>**Floresta dos Titãs** |
| [![Floresta Temperada](docs/screenshots/showcase/biomes/temperate-forest-thumb.webp)](docs/screenshots/showcase/biomes/temperate-forest.webp)<br>**Floresta Temperada** | [![Floresta Boreal](docs/screenshots/showcase/biomes/boreal-forest-thumb.webp)](docs/screenshots/showcase/biomes/boreal-forest.webp)<br>**Floresta Boreal** | [![Tundra Glacial](docs/screenshots/showcase/biomes/glacial-tundra-thumb.webp)](docs/screenshots/showcase/biomes/glacial-tundra.webp)<br>**Tundra Glacial** |
| [![Cordilheiras Alpinas](docs/screenshots/showcase/biomes/alpine-ranges-thumb.webp)](docs/screenshots/showcase/biomes/alpine-ranges.webp)<br>**Cordilheiras Alpinas** | [![Savana Dourada](docs/screenshots/showcase/biomes/golden-savanna-thumb.webp)](docs/screenshots/showcase/biomes/golden-savanna.webp)<br>**Savana Dourada** | [![Pântano Ancestral](docs/screenshots/showcase/biomes/ancestral-swamp-thumb.webp)](docs/screenshots/showcase/biomes/ancestral-swamp.webp)<br>**Pântano Ancestral** |

## Sistemas do mundo

### Da bacia ao fundo do lago

| Flora submersa na Floresta Luminescente | Queda d’água entre cristais |
| :---: | :---: |
| [![Flora submersa na Floresta Luminescente](docs/screenshots/showcase/environment/underwater-habitat.webp)](docs/screenshots/showcase/environment/underwater-habitat.webp) | [![Queda d’água entre cristais](docs/screenshots/showcase/environment/crystal-falls.webp)](docs/screenshots/showcase/environment/crystal-falls.webp) |

| Rio em uma fronteira regional | Vista aérea de um ecótono triplo |
| :---: | :---: |
| [![Rio em uma fronteira regional](docs/screenshots/showcase/environment/river-crossing.webp)](docs/screenshots/showcase/environment/river-crossing.webp) | [![Vista aérea de um ecótono triplo](docs/screenshots/showcase/environment/three-biome-valley.webp)](docs/screenshots/showcase/environment/three-biome-valley.webp) |

No ponto global `(5330, -2330)` m, o atlas atribui **33,6%, 33,5% e 32,9%** às três influências locais. A mistura orienta tanto a cor do terreno quanto a escolha da vegetação.

### A mesma paisagem em condições diferentes

| Primavera · Floresta Temperada | Outono · Floresta Temperada |
| :---: | :---: |
| [![Primavera · Floresta Temperada](docs/screenshots/showcase/simulation/spring.webp)](docs/screenshots/showcase/simulation/spring.webp) | [![Outono · Floresta Temperada](docs/screenshots/showcase/simulation/autumn.webp)](docs/screenshots/showcase/simulation/autumn.webp) |

| Neblina · Floresta Boreal | Céu limpo · Floresta Boreal |
| :---: | :---: |
| [![Neblina · Floresta Boreal](docs/screenshots/showcase/comparisons/mist.webp)](docs/screenshots/showcase/comparisons/mist.webp) | [![Céu limpo · Floresta Boreal](docs/screenshots/showcase/comparisons/clear.webp)](docs/screenshots/showcase/comparisons/clear.webp) |

São prévias controladas na mesma câmera de cada par. A primeira comparação varia a fase do ano usada pela vegetação. A segunda usa os cenários de clima do laboratório.

<details>
<summary><strong>Comparar materiais e observar detalhes da flora e dos cristais</strong></summary>

| Material original | Acabamento Painterly |
| :---: | :---: |
| [![Material original](docs/screenshots/showcase/comparisons/original.webp)](docs/screenshots/showcase/comparisons/original.webp) | [![Acabamento Painterly](docs/screenshots/showcase/comparisons/clear.webp)](docs/screenshots/showcase/comparisons/clear.webp) |

O comparador de **F1 → Pintura** mantém a geometria e o ponto de vista. Observe a variação do solo sob as coníferas.

| Flores do Pântano Ancestral | Cristal da Floresta dos Titãs |
| :---: | :---: |
| [![Flores do Pântano Ancestral](docs/screenshots/showcase/environment/swamp-wildflowers.webp)](docs/screenshots/showcase/environment/swamp-wildflowers.webp) | [![Cristal da Floresta dos Titãs](docs/screenshots/showcase/environment/titan-crystal.webp)](docs/screenshots/showcase/environment/titan-crystal.webp) |

</details>

### Ferramentas de exploração

| M · Mapa de biomas e teleporte | F1 · Laboratório de desenvolvimento |
| :---: | :---: |
| [![M · Mapa de biomas e teleporte](docs/screenshots/showcase/interface/world-map.webp)](docs/screenshots/showcase/interface/world-map.webp) | [![F1 · Laboratório de desenvolvimento](docs/screenshots/showcase/interface/laboratory.webp)](docs/screenshots/showcase/interface/laboratory.webp) |

## Engenharia do mundo

| Desafio | Decisão de implementação |
| :--- | :--- |
| Voltar ao mesmo vale | A [receita do mundo](core/configuration/terrain_settings.gd) combina seed, dimensões e [versões dos geradores](core/seeds/world_seed.gd). O relevo usa coordenadas globais. Os objetos usam fluxos de aleatoriedade separados por categoria. |
| Explorar 64 × 64 km com memória limitada | O [gerenciador](world/chunk_manager.gd) prioriza os chunks próximos. Cada [chunk](world/chunk_job.gd) cobre 64 m de lado. A origem visual se desloca durante a viagem, preservando as chaves lógicas. |
| Evitar fronteiras rígidas | O [atlas regional](procedural/biomes/regional_biome_atlas.gd) interpola influências sobre uma grade de 65 × 65 pontos. O [campo de terreno](procedural/terrain/world_field.gd) e a [distribuição vegetal](procedural/biomes/scatter.gd) consultam a mesma geografia. |
| Fazer a água acompanhar o relevo | O [fluxo acumulado](procedural/hydrology/flow_accumulation.gd) alimenta a drenagem. A [escavação do leito](procedural/hydrology/riverbed_carving.gd) e a [malha de água](procedural/hydrology/water_mesh_generator.gd) representam o mesmo curso. Profundidade, corrente e salinidade ajudam a definir o [habitat](procedural/biomes/aquatic_habitat.gd). |
| Simular flora além do que a câmera vê | A [ecologia](procedural/flora/world_ecology.gd) acompanha populações em células globais de 32 m. O [catálogo](procedural/flora/flora_catalog.gd) reúne 1.000 espécies. O [genoma](procedural/flora/plant_genome.gd) e a [aparência](procedural/flora/plant_appearance.gd) permitem variar anatomia e tecidos preservando a identidade da espécie. |
| Desenhar muita vegetação na GPU integrada | [MultiMesh e LOD](rendering/chunk_nature.gd) agrupam instâncias e reduzem detalhe com a distância. O [gerador de materiais](procedural/geometry/procedural_material_generator.gd) produz texturas reutilizadas pelo [renderizador Painterly](rendering/painter_renderer.gd). |

## Arquitetura

A [cena principal](scenes/world_demo.gd) conecta dois ritmos. A câmera determina quais malhas precisam estar prontas. O [relógio global](core/time/world_time.gd) determina até quando o ambiente precisa ser atualizado.

```mermaid
flowchart TD
    S["WorldID e receita"] --> A["Atlas e relevo"]
    A --> H["Bacias e leitos"]
    A --> J["Geração de chunks"]
    H --> J
    C["Explorador"] --> Q["Fila de streaming"]
    Q --> J
    T["Relógio"] --> B["Agenda ambiental"]
    B --> W["Clima e estações"]
    W --> H
    W --> F["Solo e flora"]
    H --> F
    F --> V["Projeção da flora"]
    J --> R["Cena 3D · Compatibility"]
    V --> R
    W --> R
```

O [agendador](core/time/simulation_scheduler.gd) distribui trabalho entre quadros, respeitando dependências. A [grade climática](procedural/biomes/climate_grid.gd) calcula condições regionais. A [projeção da flora](rendering/living_flora_view.gd) traduz o estado ecológico em exemplares visíveis. O [armazenamento](core/configuration/world_store.gd) separa as sessões por WorldID.

## Desempenho e otimização

**Travessia de 128 m em 15 s** · Windows 11 · Core i5-1235U · Intel UHD · 16 GB · perfil Leve · 1280 × 720 internos e na janela · seed `-1252060816` · raio de três chunks · sombras ativas.

| Revisão medida | FPS médio | 1% low | p95 / p99 por quadro | Pico de RAM | Geração média por chunk |
| --- | ---: | ---: | ---: | ---: | ---: |
| `73c314d` · completo | 86,68 | 29,59 | 16,85 / 29,23 ms | 619,4 MiB | 231,55 ms |
| `294bcc2` · completo | 66,54 | 20,72 | 20,32 / 40,93 ms | 626,1 MiB | 268,56 ms |
| `f121400` · travessia isolada | 95,32 | 30,51 | 15,48 / 27,02 ms | 602,1 MiB | 203,64 ms |

As duas primeiras rodadas incluem três vistas fixas e 210 chunks. A última tem aquecimento diferente e 63 chunks. Os tempos de geração abrangem vários quadros. As fotos em **Alto / 1080p e 4K** não fazem parte destas medições.

**Metas** · 30 FPS estáveis, 60 desejáveis e menos de 1 GB no perfil mais leve. Os valores de 1% low mostram quedas abaixo da meta nas rodadas completas. Na travessia isolada, a agenda ambiental atingiu 2,96 ms no p99, acima do orçamento de 2 ms. [Condições, resultados e limites](docs/PHASE_15C.md)

## Como executar

No Windows, clone ou baixe o projeto. Na raiz, abra o PowerShell e execute:

```powershell
.\tools\Preparar.ps1
.\Iniciar.cmd
```

O primeiro comando baixa a Godot 4.7.2 Standard portátil se necessário. Depois, basta abrir **Iniciar.cmd** para jogar offline. No editor, importe [project.godot](project.godot) e execute [world_demo.tscn](scenes/world_demo.tscn) com Compatibility.

**Primeiro passeio.** Abra **F1 → Exploração → Biomas**, escolha Floresta dos Titãs e clique em **Viajar para o bioma selecionado**. Use **F2** para subir até as copas. Na busca do F1, digite **água** para localizar os mergulhos e as fronteiras regionais.

## Controles

| Tecla | Ação |
| --- | --- |
| WASD + mouse | Andar e olhar |
| Espaço / Shift | Pular / correr |
| F1 / F3 | Laboratório / galeria de materiais |
| F2 | Alternar câmera livre. Espaço sobe e Ctrl desce |
| M | Abrir o mapa. A roda amplia e o clique teleporta |
| Esc / clique na cena | Fechar o laboratório ou liberar o cursor / retomar o controle |

## Testes

```powershell
.\Testar.ps1 -Rapido
.\Testar.ps1 -Rapido -Regional -TempoGrafico 300
.\Medir.ps1 -Perfil Leve -Regional -Seed -1252060816 -PreparacaoSegundos 110 -Travessia
```

A regressão rápida verifica, entre outros casos, continuidade do terreno, hidrologia e persistência. O [teste regional](tests/regional_graphics_smoke.gd) abre a cena jogável e visita os 12 biomas. Os relatórios locais ficam em `.godot/stability/reports/`. [Roteiros completos](docs/TESTING.md)

## Roadmap

- Reduzir os picos de trabalho da agenda ambiental e medir travessias mais longas em outras GPUs integradas.
- Validar o balanço de água entre sistemas e a recuperação da diversidade em regiões conectadas.
- Avaliar LOD de terreno com testes de costura e colisão nas bordas dos chunks.

[Histórico e próximas etapas](docs/ROADMAP.md) · [Critérios de estabilidade](docs/WORLD_STABILITY_REPORT.md)

## Documentação técnica

| Área | Leituras |
| --- | --- |
| Uso e diagnóstico | [Guia completo e comandos](docs/GUIA.md) · [Capturas e reprodução](docs/SHOWCASE.md) |
| Motor | [Arquitetura](docs/ARCHITECTURE.md) · [Algoritmos](docs/ALGORITHMS.md) · [Mundos e persistência](docs/WORLD_FOUNDATION.md) |
| Simulação | [Flora](docs/FLORA.md) · [Clima](docs/CLIMATE.md) · [Hidrologia](docs/HIDROLOGIA.md) · [Biomas regionais](docs/REGIONAL_BIOMES.md) |
| Renderização | [Direção artística](docs/ART_DIRECTION.md) · [Materiais](docs/MATERIAIS_PROCEDURAIS.md) · [Sombras](docs/SOMBRAS.md) · [Ambientes submersos](docs/PHASE_15C.md) |

## Autor

[**@leo9694**](https://github.com/leo9694) · Desenvolvimento independente de jogos, computação gráfica e geração procedural.
