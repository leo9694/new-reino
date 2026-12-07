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

A etapa 12 permanece sujeita ao [gate da fundação](WORLD_STABILITY_REPORT.md). Os [testes](TESTING.md) e as [limitações](KNOWN_ISSUES.md) registram o que falta verificar.

A implementação incremental das etapas 12 e 13 está no [relatório de solo e recursos](SOIL_RESOURCES.md). O gate de desempenho e integração continua aplicável às expansões seguintes.

1. Soil & Nutrient Engine.
2. Biological Resource Engine.
3. Global Flora Genome System.
4. Expansão gradual para pelo menos 12 biomas.
5. Navegação ecológica regional.
6. Ecosystem Integration Engine.
7. World Stability Laboratory.
8. Procedural Fauna Engine.

As etapas 10 e 11 integraram clima regional e estações ao mundo finito. Os limites atuais e os benchmarks estão no [relatório de clima e estações](CLIMATE.md).

O histórico da cena finita pode ser reproduzido pela tag `fase-02-base` ou pelo comando `Iniciar.ps1 -Finito`.

## Procedural Flora Engine

- **A e B** — catálogo de 200 espécies, recursos, habitat, ciclo de vida, populações, competição, dispersão e sucessão. O laboratório permite experimentar em uma amostra isolada. [Testes e resultados](FLORA.md)
- **C** — armazenamento versionado, LOD de simulação, conversão entre agregados e indivíduos e atualização de regiões descarregadas.
- **D e E** — malhas por genoma e estágio, expressão visual da saúde e integração das populações com a distribuição no mundo contínuo.
- **F** — visualização 3D e mapas botânicos, comparador regional e medições em exploração prolongada com ecologia ativa.
- **Etapa 14** — catálogo comum aos dois biomas, linhagens, variedades herdadas, mapa potencial e população residente no laboratório. A expansão para outros biomas depende da validação de diversidade em regiões conectadas e dos custos de ativação regional. [Relatório da etapa](GLOBAL_FLORA.md)
- **Estabilização 2.0** — balanços locais, regressão integrada e ensaios de escala antes da expansão. A autorização técnica para a etapa 15 depende dos critérios e evidências no [relatório de estabilidade 2.0](WORLD_STABILITY_2.md).
- **Etapa 15** — 12 biomas na geração de novos mundos, destinos no laboratório e catálogo regional com 1.000 espécies. A aprovação de desempenho, balanço hídrico e estabilidade ecológica prolongada permanece em aberto. [Biomas jogáveis e validação](REGIONAL_BIOMES.md)
- **Etapa 15B** — Depósitos minerais, flora assinatura, fenologia visual e diversidade local nos 12 biomas. O gate para a etapa 16 depende das lacunas ecológicas e de travessia registradas na auditoria. [Implementação, medições e galerias](PHASE_15B.md)
- **Etapa 15C** — Habitats submersos exploráveis, flora aquática integrada e transições ponderadas nos 12 biomas regionais. [Implementação, validação e pendências](PHASE_15C.md)
