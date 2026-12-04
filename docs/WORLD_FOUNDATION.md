# Fundação do mundo

## Auditoria inicial

O checkpoint `45e5f39` já integra relógio, ciclo de luz, 200 genomas, flora agregada com representantes, persistência por célula e origem flutuante. A cena de referência de 256 m tem um gerador próprio. A cena principal usa coordenadas ilimitadas. Seus saves ecológicos são indexados por seed e assinatura geográfica.

A hidrologia calcula fluxo e acumulação em regiões de 1 km. As conexões usam portais compartilhados em divisas regionais. As regiões são calculadas em um worker e guardadas em cache. O escoamento e o volume dos lagos avançam por um relógio separado ligado ao frame. O volume regional desaparece quando o cache é descartado. A flora recebe umidade e profundidade; seu orçamento e o de streaming são independentes.

Já existem testes ecológicos de 1, 10 e 100 anos, testes de relógio, auditoria de rios e lagos e testes gráficos. A referência anterior registrou 108,94 FPS na travessia, p95 de 15,06 ms, p99 de 19,24 ms e 444 MiB no perfil Leve. O agendador começa com 2 ms de orçamento para iniciar trabalho ambiental em lotes.
