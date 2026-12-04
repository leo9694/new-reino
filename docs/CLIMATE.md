# Clima e estações procedurais

## Auditoria

O checkpoint `63aab30` mantém a geografia finita, o calendário, o cache de bacias e a persistência por mundo. Os campos de aridez e umidade do relevo são estáticos e preservam os habitats iniciais. O balanço de água usava um multiplicador global e uma oscilação senoidal provisória. A flora recebia o mesmo fator de chuva em toda a janela ativa. Céu e nuvens já têm geometria e materiais procedurais e podem receber parâmetros meteorológicos da agenda existente.

O benchmark de referência usa `Medir.ps1 -Perfil Leve -Ceu`, seed 28491, 1280 × 720, raio três e a travessia padrão de 128 m.
