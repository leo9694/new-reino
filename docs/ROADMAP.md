# Roadmap

## Fase 02 entregue

1. Streaming, continuidade e origem flutuante.
2. Geografia multiescala, clima e transições entre floresta e deserto.
3. Materiais matemáticos, paleta e perspectiva atmosférica.
4. Árvores, arbustos, grama, flores, cactos e rochas procedurais.
5. Instanciamento, três perfis gráficos, LOD de objetos, laboratório e mapa.
6. Testes, medições e capturas.

## Antes da próxima expansão

- Medir sessões longas com deslocamento contínuo em hardware integrado adicional.
- Testar um LOD de terreno com costuras e colisões nas bordas. A geração atual usa resolução uniforme.
- Refinar locators para favorecer pontos navegáveis em regiões montanhosas.
- Avaliar hidrologia a partir do relevo atual e da distribuição de bacias.

## Fundação ambiental

- Mundo principal finito e versionado, saves independentes e cartografia global. O protótipo de referência da Fase 01 continua acessível.
- Relógio compartilhado, acompanhamento da flora viva e processamento em lotes com diagnóstico de filas. [Implementação e validação](WORLD_FOUNDATION.md)

## Próximas etapas

1. Climate Engine.
2. Seasons Engine.
3. Soil & Nutrient Engine.
4. Biological Resource Engine.
5. Global Flora Genome System.
6. Expansão gradual para pelo menos 12 biomas.
7. Navegação ecológica regional.
8. Ecosystem Integration Engine.
9. World Stability Laboratory.
10. Procedural Fauna Engine.

O histórico da cena finita pode ser reproduzido pela tag `fase-02-base` ou pelo comando `Iniciar.ps1 -Finito`.

## Procedural Flora Engine

- **A e B** — catálogo de 200 espécies, recursos, habitat, ciclo de vida, populações, competição, dispersão e sucessão. O laboratório permite experimentar em uma amostra isolada. [Testes e resultados](FLORA.md)
- **C** — armazenamento versionado, LOD de simulação, conversão entre agregados e indivíduos e atualização de regiões descarregadas.
- **D e E** — malhas por genoma e estágio, expressão visual da saúde e integração das populações com a distribuição no mundo contínuo.
- **F** — visualização 3D e mapas botânicos, comparador regional e medições em exploração prolongada com ecologia ativa.
