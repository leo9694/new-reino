# Bastidores da galeria

[Voltar à apresentação](../README.md) · [Social Preview em 1280 × 640](screenshots/showcase/banner/social-preview.jpg)

## Reprodução

A base jogável é `8a9c0cc`. A [ferramenta de captura](../tools/showcase.gd) estende o [ensaio regional](../tests/regional_graphics_smoke.gd) e abre a cena principal em Godot 4.7.2 Standard, Compatibility. Os registros foram feitos em Windows 11 na Intel UHD, com o perfil Alto em 1920 × 1080 e, para os destaques, 3840 × 2160. A seed é `-1252060816`. O relógio começa ao meio-dia. Os resultados de desempenho no README vêm de outros ensaios identificados na tabela.

Na raiz do projeto, com a Godot instalada pelo script de preparação, execute em PowerShell:

```powershell
. ./tools/Godot.ps1
$base = @('--path', '.', '--resolution', '1920x1080', '--script', 'res://tools/showcase.gd', '--', '--benchmark', '--regional')
& $GodotConsole @base --signature-gallery --water
& $GodotConsole @base --landscapes
& $GodotConsole @base --details
```

- A primeira passagem visita o atlas. Para repetir uma região, acrescente, por exemplo, `--biome=11`. Os números são de 1 a 12, enquanto o índice interno começa em zero. A interface só aparece nas fotos do mapa e do laboratório.
- A segunda passagem procura a maior terceira influência em uma amostragem do atlas, depois enquadra um rio, uma queda e as copas dos Titãs. A terceira compara o clima e o material na floresta boreal e procura cristais na floresta luminescente.
- `--benchmark` isola a execução dos saves. `--regional` ativa a receita regional nessa sessão. O desenho é suspenso enquanto a fila de geração trabalha. Volta a ser ativado antes das fotos, com espera para estabilização e leitura após o desenho do quadro. É necessária uma janela gráfica.
- Os candidatos ficam em `.godot/showcase/`, fora do Git. É possível usar `--capture-dir=res://.godot/outra-pasta`. A ordem das instâncias pode variar. Verifique o enquadramento antes de substituir uma imagem. Nuvens e vento continuam em movimento entre exposições.
- Na comparação sazonal, a projeção visual usa 10% e 65% do ciclo anual, como no teste regional. Para neblina e céu limpo, a ferramenta usa as prévias do laboratório. A comparação de pintura alterna o controle da própria interface.

## Seleção

A seleção reúne 34 quadros distintos, incluindo a cena da capa. A grade usa 12 miniaturas de 480 × 270. Oito destaques foram renderizados novamente ou acrescentados em 3840 × 2160. A capa de 3840 × 1440 usa as linhas 360 a 1799 de `hd-1070-0.png` (17h50). O Social Preview usa um recorte central da mesma foto, reduzido para 1280 × 640. Só há corte, redimensionamento e compressão.

Os comandos acima reproduzem a sessão base em Full HD. Para a seleção 4K, uma sessão temporária usou `root.content_scale_size = Vector2i(3840, 2160)` no modo viewport. Depois da estabilização, a câmera esperou mais 2,2 s e oito quadros desenhados por foto. A leitura direta da textura confirmou as dimensões antes da gravação. Esse tempo extra permite que o quadro se estabilize, sem acumulação de amostras. Para a capa e o destaque das 23h, a câmera usou campo de visão de 54° na região de (2160, −5840) m. O par das 12h e 23h manteve a mesma transformação e campo de visão de 64°.

A pasta de evidências herda o [marcador de exclusão](screenshots/.gdignore) do Godot.

| Arquivo local de origem | Imagem publicada |
| --- | --- |
| `hd-1070-0.png` | [Capa](screenshots/showcase/banner/crystal-grove.webp) |
| `hd-1380-2.png` | [Vista noturna](screenshots/showcase/featured/crystal-ridge-night.webp) |
| `01-0-2.png` | [lowland-forest](screenshots/showcase/biomes/lowland-forest.webp) |
| `02-0-3.png` | [great-desert](screenshots/showcase/biomes/great-desert.webp) |
| `03-0-1.png` | [equatorial-forest](screenshots/showcase/biomes/equatorial-forest.webp) |
| `04-0-1.png` | [tropical-forest](screenshots/showcase/biomes/tropical-forest.webp) |
| `05-0-4.png` | [titan-forest](screenshots/showcase/biomes/titan-forest.webp) |
| `06-0-3.png` | [temperate-forest](screenshots/showcase/biomes/temperate-forest.webp) |
| `07-0-0.png` | [boreal-forest](screenshots/showcase/biomes/boreal-forest.webp) |
| `08-0-3.png` | [glacial-tundra](screenshots/showcase/biomes/glacial-tundra.webp) |
| `09-0-1.png` | [alpine-ranges](screenshots/showcase/biomes/alpine-ranges.webp) |
| `10-0-2.png` | [golden-savanna](screenshots/showcase/biomes/golden-savanna.webp) |
| `11-0-8.png` | [ancestral-swamp](screenshots/showcase/biomes/ancestral-swamp.webp) |
| `hd-1380-1.png` | [luminescent-forest](screenshots/showcase/biomes/luminescent-forest.webp) |
| `hd-lake.png` | [ancestral-swamp-lake](screenshots/showcase/featured/ancestral-swamp-lake.webp) |
| `hd-root-11.png` | [ancestral-swamp-roots](screenshots/showcase/featured/ancestral-swamp-roots.webp) |
| `hd-root-5.png` | [titan-forest-ground](screenshots/showcase/featured/titan-forest-ground.webp) |
| `hd-canopy.png` | [titan-forest-canopy](screenshots/showcase/featured/titan-forest-canopy.webp) |
| `hd-day.png` | [luminescent-forest-day](screenshots/showcase/featured/luminescent-forest-day.webp) |
| `hd-night.png` | [luminescent-forest-night](screenshots/showcase/featured/luminescent-forest-night.webp) |
| `hd-mushroom.png` | [glowing-mushrooms](screenshots/showcase/featured/glowing-mushrooms.webp) |
| `underwater.png` | [underwater-habitat](screenshots/showcase/environment/underwater-habitat.webp) |
| `cascade-4.png` | [crystal-falls](screenshots/showcase/environment/crystal-falls.webp) |
| `river-4.png` | [river-crossing](screenshots/showcase/environment/river-crossing.webp) |
| `boundary-0.png` | [three-biome-valley](screenshots/showcase/environment/three-biome-valley.webp) |
| `temperada_estacao_1.png` | [spring](screenshots/showcase/simulation/spring.webp) |
| `temperada_estacao_3.png` | [autumn](screenshots/showcase/simulation/autumn.webp) |
| `weather-7.png` | [mist](screenshots/showcase/comparisons/mist.webp) |
| `weather-8.png` | [clear](screenshots/showcase/comparisons/clear.webp) |
| `original.png` | [original](screenshots/showcase/comparisons/original.webp) |
| `mapa_biomas.png` | [world-map](screenshots/showcase/interface/world-map.webp) |
| `lab.png` | [laboratory](screenshots/showcase/interface/laboratory.webp) |
| `flora_11.png` | [swamp-wildflowers](screenshots/showcase/environment/swamp-wildflowers.webp) |
| `cristais_05.png` | [titan-crystal](screenshots/showcase/environment/titan-crystal.webp) |

## Sugestão para o GitHub

**About** — Motor procedural 3D em Godot 4 e GDScript com 12 biomas, hidrologia, clima regional e flora simulada em um mundo de fantasia de 64 × 64 km.

**Tópicos** — `godot` `godot4` `gdscript` `procedural-generation` `world-generation` `terrain-generation` `game-development` `simulation` `ecosystem` `shaders` `3d` `open-world` `procedural-terrain` `hydrology`
