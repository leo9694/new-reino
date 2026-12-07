# Etapa 15B — Diversidade visual e validação

## Marco A — Checkpoint e matriz inicial

A base jogável está no commit `da33e54`. As cenas finitas, os WorldIDs e os estados ecológicos seguem como referência. A medição regional dessa base está no [relatório visual](BIOME_VISUAL_OVERHAUL.md). A matriz a seguir resume as evidências das [validações da fundação](WORLD_STABILITY_REPORT.md), [estabilização 2.0](WORLD_STABILITY_2.md), [biomas regionais](REGIONAL_BIOMES.md) e [roteiros de teste](TESTING.md).

| Escopo | Estado inicial | Evidência e lacuna |
| --- | --- | --- |
| 1–3 · Terreno, streaming, renderização e materiais | Aprovado por regressão | Colisão, costuras, limite de mundo, LOD, cache, materiais periódicos, comparação Painterly e Compatibility. Falta medir a exploração da versão regional por 30–60 minutos. |
| 4 · Hidrologia e água | Parcial, gate integrado reprovado | A auditoria de lagos e rios e o balanço local passaram. Atmosfera, solo e bacias continuam com unidades e fluxos de fronteira distintos. |
| 5 e 7 · Flora, reprodução e retomada | Parcial | Ensaios de coortes, regeneração, dispersão, recarga e remessas foram executados. Falta equivalência entre trajetórias com diferentes Simulation LODs. |
| 6 e 8 · Tempo, geografia e saves | Aprovado por regressão | Relógio, pausa, recarga, fronteiras de 64 km e isolamento por WorldID. |
| 9 · Scheduler | Gate experimental reprovado | Picos acima de 2 ms e atraso após saltos. Reavaliar filas e p99. |
| 10 e 11 · Clima, estações e neve | Parcial | Grade, chuva, vento, neve visual, calendário e sazonalidade amostrados. Sem balanço de neve transportada entre células e bacia. |
| 12–13 · Solo, água, NPK e recursos | Aprovado localmente | Balanços, ciclos e consumo verificados em redes pequenas e parcelas seculares. Falta sustentabilidade conectada nos 12 biomas e contabilização volumétrica entre sistemas. |
| 14 · Genética e raridade | Parcial | IDs, parentesco, filtro e compartilhamento exercitados. Falta verificar persistência de raras em escala regional e a correspondência visual entre regiões. |
| 15 · Atlas, flora assinatura e minerais | Parcial | 12 destinos em jogo, catálogo regional e copa em três LODs verificados. Sem auditoria de famílias minerais por bioma, cobertura foto a foto de flora assinatura nem comparação intrabioma e sazonal completa. |
| Sistemas combinados · Memória, 1% low e equilíbrio | Parcial | A base teve 24,96 FPS no 1% low da travessia regional. A varredura de cache limita retenção local. Falta ensaio longo com as combinações regionais alteradas e custo metabólico específico de formas fantásticas. |

## Direção artística

As referências enviadas orientam a separação entre formas botânicas, estágios com flores e frutos, e minerais com facetas, veios e bases rochosas. A paleta do cenário segue a [referência Painterly Fantasy](reference/painterly-fantasy.png). As capturas da etapa são produzidas pelo mundo jogável.
