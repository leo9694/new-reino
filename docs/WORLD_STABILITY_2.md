# Estabilização ambiental 2.0

Checkpoint world-stability-2-base em 4453770. Os roteiros usam sessões temporárias ou o modo de benchmark. Os saves do jogador foram preservados.

## Critérios

60 FPS estáveis no perfil Leve a 720p, alvo de 90 FPS médios, aproximadamente 2 ms de orçamento ambiental, RAM residente abaixo de 1 GiB e resolução de P0/P1 antes de recomendar a expansão. FPS médio, percentis, perdas e atrasos são relatados separadamente.

## Auditoria inicial

A revisão parte de três riscos reproduzidos: picos em saltos do relógio, perda de diversidade em parcelas isoladas e ausência de balanço volumétrico ponta a ponta. A leitura do runtime também identificou truncamento silencioso nas remessas de sementes, retirada excessiva de matéria orgânica próxima de zero e trabalho repetido da projeção. As áreas e dependências estão em [Integração](SYSTEM_INTEGRATION.md), [Propriedade](DATA_OWNERSHIP.md) e [Simulação](SIMULATION_PIPELINE.md).
