# Desempenho medido

Medição local de 30/11/2026 por `Medir.ps1` na Godot Standard 4.7.2 (ed1daf0bf). Windows 11 Pro, build 26300, Intel Core i5-1235U (10 núcleos, 12 threads), Intel UHD Graphics (driver 32.0.101.7088), 15,69 GiB de RAM visível e cerca de 49 GiB livres no volume C. A cena iniciou com OpenGL 3.3, Compatibility, 1280 × 720 e perfil Leve. O Git disponível era 2.54.0.windows.1.

O benchmark mede o intervalo entre notificações de renderização consecutivas com o relógio monotônico. Após regenerar cinco seeds e aquecer por dois segundos, mede quatro segundos parado e oito segundos em voo automatizado. O pico de RAM residente é o `PeakWorkingSet64` do processo Godot amostrado pelo PowerShell durante a execução.

| Cenário | Frames registrados | FPS médio | Frame p95 | Frame p99 | Maior frame | Objetos no frame final | Draw calls | Primitivas informadas |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Parado | 455 | 113,51 | 12,25 ms | 18,15 ms | 21,91 ms | 121 | 5 | 33.008 |
| Voo | 929 | 116,08 | 11,24 ms | 15,35 ms | 19,15 ms | 137 | 5 | 33.040 |

Os objetos e as primitivas são os contadores do renderizador, incluindo o HUD. O terreno contém 16.641 vértices e 32.768 triângulos. O processo atingiu **262,0 MiB** de pico de RAM residente durante o benchmark. Memória gráfica compartilhada fica fora desta medição.

| Seed | Geração ativa | Tempo até publicar | Maior bloco de geração |
| ---: | ---: | ---: | ---: |
| 28491 (inicial) | 50,43 ms | 225,91 ms | 4,80 ms |
| 0 | 52,16 ms | 201,80 ms | 3,03 ms |
| 1 | 86,83 ms | 368,00 ms | 5,03 ms |
| −42 | 61,42 ms | 244,33 ms | 2,16 ms |
| 28491 | 47,03 ms | 184,14 ms | 2,33 ms |
| 2147483647 | 51,35 ms | 199,63 ms | 2,57 ms |

Geração ativa soma os intervalos de trabalho na thread principal, incluindo pintura, malha e colisão. O tempo até publicar inclui a espera entre frames. A primeira implementação usava colisão de malha e pintava os vértices em uma etapa. O maior bloco daquela execução foi 89,98 ms. Com pintura incremental e colisão por mapa de alturas, o maior bloco da medição final foi 5,03 ms. A publicação dos recursos ainda é síncrona na thread principal.

`Testar.ps1` passou nas cinco seeds, com verificações de determinismo, validade da geometria, bordas de grades independentes, troca de malha, colisão e laboratório. Uma execução gráfica também verificou caminhada, salto, abertura do painel, seed aleatória e restauração.

As metas de FPS médio e RAM foram atingidas neste cenário curto de terreno finito. O maior frame ficou abaixo de 33,3 ms nos trechos medidos com terreno pronto. O p99 em repouso ficou acima de 16,7 ms. Cargas prolongadas e a expansão com vegetação e streaming ainda precisam de medições próprias. [Monitores da Godot](https://docs.godotengine.org/en/4.7/classes/class_performance.html)
