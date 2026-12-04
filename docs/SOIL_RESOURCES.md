# Solo e recursos biológicos

## Auditoria inicial

Checkpoint `soil-resources-base` em `c9eaea1`. Antes desta revisão, a fertilidade era usada para repor nutrientes por interpolação e toda a matéria morta cabia num único índice. A API de alimentação calculava frações sobre a biomassa total e podia recuperar imediatamente parte de um recurso colhido. Os motores usam o mesmo relógio e o diário de células de 32 m já persiste a flora por WorldID.

A fundação registra riscos de latência em saltos climáticos e conservação entre sistemas. A integração mantém esses critérios abertos e começa com balanços mensuráveis e migração dos registros anteriores.
