# Referência da Fase 02

Revisão `da263c9`, executada em 30/11/2026 com Godot Standard 4.7.2, OpenGL 3.3, Compatibility, Intel UHD 32.0.101.7088 e 1280 × 720. `Testar.ps1` passou com cinco seeds. `Medir.ps1` abriu e renderizou a demonstração finita.

| Cenário | FPS médio | Frame médio | p95 | p99 | Frame máximo | FPS do pior frame | Draw calls | Primitivas do renderizador |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Parado | 117,97 | 8,48 ms | 9,82 ms | 12,69 ms | 13,80 ms | 72,46 | 5 | 33.008 |
| Voo | 118,09 | 8,47 ms | 9,85 ms | 14,30 ms | 19,10 ms | 52,36 | 5 | 33.040 |

Pico residente de 261,9 MiB. Seis gerações, incluindo o carregamento inicial e cinco seeds, levaram 45,56–52,00 ms de trabalho, 184,57–203,96 ms até publicação e 3,39 ms no maior bloco.

A auditoria encontrou uma única grade de 256 m, sem chunk manager. O amostrador de altura, o hash, a grade incremental com normal central, o heightmap de colisão, o controlador, a iluminação e o laboratório são os pontos de partida. A cena finita continua disponível como referência histórica.

