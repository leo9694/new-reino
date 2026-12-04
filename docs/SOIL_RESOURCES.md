# Solo e recursos biológicos

## Auditoria inicial

Checkpoint `soil-resources-base` em `c9eaea1`. Antes desta revisão, a fertilidade era usada para repor nutrientes por interpolação e toda a matéria morta cabia num único índice. A API de alimentação calculava frações sobre a biomassa total e podia recuperar imediatamente parte de um recurso colhido. Os motores usam o mesmo relógio e o diário de células de 32 m já persiste a flora por WorldID.

A fundação registra riscos de latência em saltos climáticos e conservação entre sistemas. A integração mantém esses critérios abertos e começa com balanços mensuráveis e migração dos registros anteriores.

## Propriedade e unidades

| Estoque | Fonte de verdade | Unidade |
| --- | --- | --- |
| Água dos rios e lagos | Hidrologia da região | m³ e m³/s |
| Água no solo | Dois reservatórios da célula ecológica | mm, equivalentes a L/m² |
| N, P e K | Solo superficial, zona radicular e reserva mineral | g/m² de cada nutriente |
| Matéria morta | Dois estoques no solo, decomposição rápida e lenta | kg secos/m² |
| Biomassa viva | Coorte da flora, com tecidos como partes da mesma biomassa | kg secos/m² na escala de calibração da simulação |
| Sementes | Banco já usado por dispersão e germinação | Sementes esperadas, com massa nominal de 0,004 kg/m² por unidade |

O perfil mistura areia, argila e silte com coordenadas globais, seed, altitude, umidade, aridez, inclinação e margem. Rocha, compactação e profundidade modulam armazenamento, ponto de murcha, vazão entre camadas e drenagem. Os tipos exibidos no mapa são rótulos do perfil contínuo.

O relógio e a grade climática existentes fornecem chuva, temperatura e demanda evaporativa. Cada passo ecológico agrega chuva recente, limita a infiltração e a evaporação e drena o excesso. Uma entrada capilar aproximada representa influência de margens. A água retirada pelas raízes é debitada uma vez, com demanda em cada camada e limitação proporcional. A água e o NPK disponíveis limitam o crescimento. As perdas de biomassa, sementes inviáveis e tecidos que deterioram alimentam os dois reservatórios de matéria morta. A decomposição repõe NPK conforme temperatura, umidade e saturação. A reserva mineral decai por intemperismo. O indicador de fertilidade é calculado a partir dos estoques.

A equação hídrica da célula registra entradas, evaporação, transpiração, excesso e drenagem. O escoamento sai pela fronteira contábil local. A drenagem dos rios já é calculada pelo motor hídrico e o lançamento deste excesso sobre as mesmas entradas duplicaria a precipitação na arquitetura atual. A realimentação volumétrica entre os motores segue pendente. A fixação de nitrogênio, a deposição atmosférica e a sedimentação dinâmica também seguem pendentes.

## Produção, consulta e consumo

O perfil de cada espécie deriva da anatomia, da estratégia de raízes e do tecido visual existentes. Em cada passo, a flora limita crescimento e reserva biomassa para sementes. Folhas, grama, ervas, frutos, flores, pólen, néctar, raízes, tubérculos, madeira, casca, resina, fibras e tecidos suculentos usam frações da biomassa da coorte. A parte estrutural restante fica implícita. O agregado comestível é uma soma de tecidos existentes. Estágio de vida, fenologia e condições da célula regulam produção e deterioração.

- `WorldEcology.query_resource(key, kind, species)` consulta a célula residente e permite filtrar por espécie.
- `consume_resource(key, kind, requested, species)` retorna o que foi efetivamente retirado. As chamadas são síncronas na thread principal. A ordem de alocação de uma solicitação usa o ID ordenado das espécies.
- `region_resources(region, kind, species)` soma até 64 células numa região de 256 m. O retorno explicita o número de células residentes. A consulta devolve kg secos ou sementes esperadas e água em litros.
- `individual_resource(key, species, birth, kind)` estima a parcela de um representante ativo. O indivíduo compartilha o estoque da coorte. O consumo altera essa coorte.
- `Population.resource_profile(id).food_profile(kind)` fornece energia, proteína aproximada, água, fibras, digestibilidade, altura, defesa física e tag alimentar.

Consumo de pastagem reduz a biomassa e pode reduzir cobertura. A remoção de lenho e raízes também reduz a quantidade de plantas na coorte. A recuperação depende de água, nutrientes e fenologia. O laboratório usa cópias das células, inclusive nos ensaios com consumo repetido.

## Escalas, persistência e diagnóstico

O estado dinâmico permanece nas células ecológicas de 32 m e usa as janelas e passos de Simulation LOD existentes. A vista regional é calculada a partir das células conhecidas, sem criar um segundo depósito. A camada global mostra potencial geográfico. Regiões descarregadas preservam o último estado e recuperam o tempo ao retornar, com a aproximação histórica climática já usada pela flora. A atividade ecológica global agregada fora de todas as janelas ainda não está em execução contínua.

Saves versão 1 e 2 migram na abertura, com perfil derivado e estoques iniciais calibrados pelos índices antigos. O formato 3 grava reservatórios, fluxos acumulados e tecidos no mesmo arquivo versionado da vegetação. O catálogo, a geografia e os WorldIDs mantêm as versões anteriores. As novas etapas funcionam dentro do trabalho da flora no agendador. A fila deixa de iniciar novas células ao atingir 200 µs no solo ou 100 µs nos tecidos. Uma célula em execução termina o passo para publicar o estado junto. **F1 → Desempenho** exibe os tempos separados.

**F1 → Solo** mostra perfil, umidade, minerais, matéria orgânica e fluxos, com camadas locais e mapa global potencial. **F1 → Recursos** mostra estoques por espécie e região e permite testar consumo diário por sete dias na cópia. O material compartilhado do terreno usa uma amostra suavizada da célula do jogador para pigmentar o primeiro plano por umidade, argila e matéria orgânica, sem emendas. A folhagem próxima usa os estoques de flores e frutos para a aparência.

## Ensaios e critérios

O teste dedicado verificou a composição e a repetibilidade do solo, balanços de água e NPK, crescimento limitado por água e nutrientes, decomposição, maturidade, sazonalidade de frutos, consumo parcial e excessivo, regeneração gradual, equivalência entre célula e região e recarga dos estoques. Foram verificadas as 200 espécies em cada uma das cinco seeds. Os microcosmos chegaram a 1, 10, 100, 500 e 1.000 anos com tolerância de 0,04 g/m² por vetor de nutrientes acumulado. No ano 1.000, a faixa observada foi de 100,74–128,96 mm de água e 0,4620–0,7655 kg secos/m² de biomassa. O microcosmo secular usa uma coorte terrestre por seed com chuva controlada.

A primeira projeção por instância esgotou o buffer de parâmetros do renderizador Compatibility no roteiro gráfico. A revisão usa um parâmetro no material compartilhado, com transição gradual, e preserva os mesmos estoques ecológicos.

Depois dessa correção, a checagem gráfica focada passou com os dois laboratórios, avanço de experimento em cópia e leitura da pigmentação do solo. A varredura completa de streaming e memória também passou. Os perfis de tecidos passaram a percorrer apenas compartimentos ativos, com taxas calculadas uma vez por passo e consultas a estoques iniciais sem alocar arrays.

A suíte `Testar.ps1 -Rapido -Grafico -TempoGrafico 300` passou nos 21 roteiros em 157,55 s, incluindo a regressão gráfica dos laboratórios. O teste gráfico usou 77,02 s e terminou sem falhas. A varredura estendida `-Memoria` passou em 28,42 s. O aumento do limite externo do processo preserva as asserções de publicação, colisão e retenção.

| Critério | Estado |
| --- | --- |
| Perfis procedurais, limites físicos e conservação local | Validado nos ensaios de reservatório |
| Competição por recursos, maturidade, consumo e regeneração | Validado por amostras e perfis genéticos |
| Persistência e representação regional | Equivalência verificada nas células conhecidas. A projeção regional não mantém estoque duplicado |
| Fluxos completos entre bacias e solo | Pendente. A drenagem já é contabilizada como saída do solo |
| Dinâmica milenar de toda a diversidade e de áreas não visitadas | Pendente. O ensaio milenar é local |
| Orçamento de thread principal | Avaliado separadamente por passagem no roteiro gráfico |

Reservas assíncronas de consumo, rastreio de cada fruto, estoque físico individual, métricas detalhadas de toxicidade e decomposição independente por tecido são extensões pendentes. O consumo atual é atômico no passo síncrono da thread principal. Não há população de consumidores no mundo. Para fauna futura, as tags e as consultas são uma base de API, com cobertura explicitada pelo índice regional.

## Medições

Intel Core i5-1235U, Intel UHD, Windows 11, Godot 4.7.2 Compatibility e seed 28491. Perfil Leve a 1280 × 720, com sombras. A travessia de 128 m tem a mesma geometria de percurso nos roteiros `-Ceu` e `-Ceu -Solo`. A carga de outros processos variou entre passagens, portanto a comparação registra o comportamento observado e não atribui as diferenças ao solo.

| Travessia | FPS médios | 1% low | Frame médio em ms | p95 em ms | p99 em ms | RAM de pico do roteiro |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Base | 70,97 | 20,29 | 14,09 | 23,05 | 34,96 | 470,9 MiB |
| Integração após correção do shader | 97,00 | 34,79 | 10,31 | 15,85 | 21,49 | 485,7 MiB |
| Revisão com tecidos otimizados | 115,08 | 49,75 | 8,69 | 11,26 | 15,72 | 481,0 MiB |

Na passagem de integração, o avanço de 14 dias registrou 112,92 FPS médios, p95 de 13,22 ms e p99 de 17,00 ms. Dentro da flora, solo e tecidos registraram p95 de 0,107 e 0,710 ms, com picos de 0,919 e 2,218 ms. A agenda ambiental teve p99 de 3,610 ms e pico de 6,300 ms. Uma consulta regional sobre 52 células residentes demorou 6,509 ms, com 81 células no cache total. A janela terminou com sete dias ecológicos pendentes.

A repetição otimizada, observada sem outra instância da Godot, registrou 118,22 FPS no salto, p95 de 8,92 ms e p99 de 14,30 ms. Solo e tecidos registraram p95 de 0,089 e 0,558 ms, com picos de 0,472 e 2,049 ms. O p95 da agenda foi 1,974 ms, o p99 foi 3,724 ms e o pico foi 7,849 ms. A consulta regional levou 3,483 ms, com 1.339 coortes e 81 células residentes, das quais 52 pertenciam à região consultada. Após dez segundos, a fila ainda tinha sete dias ecológicos pendentes. A passagem anterior teve outra instância gráfica aberta.

## Gate

**Implementação funcional. Próxima expansão bloqueada.** A travessia final cumpriu a meta de FPS médio, p99 e RAM na passagem de referência. O p95 dos tecidos excedeu 0,10 ms e a agenda ainda supera o orçamento de 2 ms em parte dos quadros durante saltos. Também faltam o acoplamento volumétrico da drenagem com a rede fluvial e a evolução regional de longo prazo fora das janelas. Os ensaios dão evidência de estabilidade local, sem extrapolar o resultado para o ecossistema inteiro.
