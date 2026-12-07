# Procedural World Engine

Explore um mundo procedural de fantasia natural com 12 biomas terrestres, ecótonos e habitats submersos. A cena principal tem 64 × 64 km por padrão e gera terreno, água e flora durante a exploração. Projeto para Godot 4.7.2 Standard, renderizador Compatibility e execução offline.

## Jogar no Windows

Abra **Iniciar.cmd** com dois cliques. Em outro computador, execute `tools\Preparar.ps1` uma vez para obter a Godot portátil oficial.

| Controle | Ação |
| --- | --- |
| WASD e mouse | Caminhar e olhar |
| Espaço e Shift | Pular e correr |
| Esc e clique na cena | Liberar e recapturar o mouse |
| F1 | Abrir ou fechar o laboratório |
| F2 | Alternar a câmera livre |
| F3 | Abrir diretamente a galeria de materiais |
| M | Abrir ou fechar o mapa mundial. Clique para teleportar e use a roda para ampliar |
| Espaço e Ctrl em voo | Subir e descer |

O minimapa no canto superior direito mostra 1 × 1 km ao seu redor, com relevo sombreado, mar, rios e lagos das regiões carregadas e uma seta que indica sua direção. O horário do mundo aparece logo abaixo. O minimapa e o mapa mundial usam a mesma orientação, com norte acima, sul abaixo, oeste à esquerda e leste à direita.

No laboratório, **Mundo** altera seed e geração, **Gráficos** troca perfis e detalhes, **Dados** exibe métricas e localiza biomas, e **Mapa** amostra as máscaras ambientais. Em **Vegetação**, controle densidades, LOD e composição. Em **Arte**, ajuste paleta, luz e profundidade atmosférica. Em **Sombras**, controle a projeção solar, o contato e a comparação entre os modos. Em **Pintura**, alterne entre Painterly e Original na mesma câmera e ajuste as cores da luz e da sombra. Para testar os dois biomas na mesma seed, abra **F1 → Dados** e escolha **Floresta**, **Deserto** ou **Transição**. Ao regenerar, o explorador retorna a um ponto de floresta determinado pela seed.

Os quatro perfis usam densidade integral e raio de três chunks. **Ultra Leve** usa 540p, malhas simplificadas mais cedo e sombras de contato. **Leve** usa 720p e sombras solares de curto alcance. **Equilibrado** usa 900p e amplia as sombras e o detalhe. **Alto** usa 1080p, mantém as malhas detalhadas por mais distância e oferece sombras de maior resolução. A resolução e as densidades podem ser ajustadas separadamente pelo laboratório.

## Desenvolvimento

**F1 → Tempo** controla e inspeciona o relógio do mundo, a simulação contínua da flora e as plantas próximas. **F1 → Flora** mantém o catálogo e os experimentos independentes. [Como funciona a flora contínua](docs/FLORA.md#flora-contínua-no-mundo)

**F1 → Mundo** permite trocar seed e dimensões. **F1 → Geografia** abre seus saves e o atlas. **F1 → Desempenho** mostra os custos da fila ambiental e permite exportar uma medição. [Mundos finitos, saves e agenda](docs/WORLD_FOUNDATION.md)

**F1 → Clima** mostra a estação, o tempo local e nove camadas climáticas. Clique no mapa para inspecionar outra região. Os ensaios permitem ver a resposta de uma espécie a chuva intensa, seca, calor ou frio. O avanço do calendário pede confirmação. [Clima e estações](docs/CLIMATE.md)

**F1 → Água e ecótonos** leva a habitats reais e regiões de transição. Consulte profundidade, substrato, condições da água, flora aquática e pesos dos biomas. Use a câmera livre de **F2** para explorar a coluna d’água. [Ambientes submersos e ecótonos](docs/PHASE_15C.md)

| Comando PowerShell | Uso |
| --- | --- |
| `.\Iniciar.ps1 -Editor` | Abrir o editor Godot |
| `.\Iniciar.ps1 -Resolucao 960x540` | Abrir com resolução interna e de janela explícitas |
| `.\Iniciar.ps1 -Finito` | Abrir a demonstração da Fase 01 |
| `.\tools\Verificar.ps1` | Conferir ambiente e ferramentas |
| `.\Testar.ps1 -Rapido` | Rodar os testes de regressão a cada ajuste |
| `.\Testar.ps1` | Rodar a suíte completa, incluindo a varredura prolongada de streaming |
| `.\Testar.ps1 -Grafico` | Incluir teste de navegação, laboratório e mapa em janela |
| `.\Medir.ps1` | Medir o mundo no perfil Leve a 720p |
| `.\Medir.ps1 -Perfil Ultra` | Medir o perfil Ultra Leve a 720p |
| `.\Medir.ps1 -Perfil Equilibrado` | Medir o perfil Equilibrado a 720p |
| `.\Medir.ps1 -Perfil Alto` | Medir o perfil Alto a 720p para comparar os perfis |
| `.\Medir.ps1 -Perfil Alto -ResolucaoDoPerfil` | Medir o perfil Alto na resolução interna de 1080p |
| `.\Medir.ps1 -Capturar` | Medir e salvar três capturas reais |
| `.\Medir.ps1 -Vegetacao -Capturar` | Medir por camada e salvar paisagens e detalhes da vegetação |
| `.\Medir.ps1 -Arte -Capturar` | Medir material, névoa e iluminação |
| `.\Medir.ps1 -Sombras -Capturar` | Comparar camadas de sombra e salvar as imagens |
| `.\Medir.ps1 -Pintura -Capturar` | Comparar Painterly e Original e capturar os dois biomas em cinco seeds |
| `.\Medir.ps1 -Perfil Leve -Paisagem -Capturar` | Medir a paisagem e capturar vistas, vegetação, trilha e cinco seeds |
| `.\Medir.ps1 -Perfil Leve -Campos -Capturar` | Comparar densidades de grama, normais e triplanar |
| `.\Medir.ps1 -Perfil Leve -Materiais -Capturar` | Medir geração e mistura de materiais, capturar mundo e galeria |
| `.\Medir.ps1 -Perfil Leve -Ceu -Capturar` | Medir o mundo e registrar as nuvens em movimento |
| `.\Medir.ps1 -Perfil Leve -Biomas -Capturar` | Medir o mundo e capturar a flora e os solos dos dois biomas |
| `.\Medir.ps1 -Perfil Leve -Hidrologia -Capturar` | Medir rios, lagos, cachoeiras e o custo da água |
| `.\Medir.ps1 -Perfil Leve -Fundacao -Capturar` | Medir flora acelerada, litoral, fronteira e capturar o atlas |
| `.\Medir.ps1 -Referencia` | Repetir o benchmark da cena finita |

O modo rápido mantém as verificações com cinco seeds, costuras, vegetação, colisão e recriação de chunks. A suíte completa acrescenta 20 mudanças de centro para verificar retenção e memória. As duas usam passos simulados fixos no modo headless e mostram a duração real de cada teste. A opção `-Grafico` acrescenta o teste em janela no relógio real e pode ser combinada com qualquer modo.

[Arquitetura](docs/ARCHITECTURE.md) · [Algoritmos](docs/ALGORITHMS.md) · [Direção artística](docs/ART_DIRECTION.md) · [Desempenho](docs/PERFORMANCE.md) · [Roadmap](docs/ROADMAP.md) · [Vegetação](docs/VEGETACAO.md) · [Sombras](docs/SOMBRAS.md) · [Painterly e benchmarks](docs/PAINTERLY_PERFORMANCE.md) · [Paisagem v5](docs/PAISAGEM_V5.md) · [Acabamento painterly](docs/ACABAMENTO_PAINTERLY.md) · [Campos e terreno](docs/CAMPOS_PAINTERLY.md) · [Materiais procedurais](docs/MATERIAIS_PROCEDURAIS.md) · [Materiais painterly 1.1](docs/MATERIAIS_PAINTERLY_1_1.md) · [Nuvens painterly](docs/NUVENS_PAINTERLY.md) · [Detalhes dos biomas](docs/DETALHES_DOS_BIOMAS.md) · [Hidrologia procedural](docs/HIDROLOGIA.md)
