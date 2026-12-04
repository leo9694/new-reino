# Clima e estações procedurais

## Auditoria

O checkpoint `63aab30` mantém a geografia finita, o calendário, o cache de bacias e a persistência por mundo. Os campos de aridez e umidade do relevo são estáticos e preservam os habitats iniciais. O balanço de água usava um multiplicador global e uma oscilação senoidal provisória. A flora recebia o mesmo fator de chuva em toda a janela ativa. Céu e nuvens já têm geometria e materiais procedurais e podem receber parâmetros meteorológicos da agenda existente.

O benchmark de referência usa `Medir.ps1 -Perfil Leve -Ceu`, seed 28491, 1280 × 720, raio três e a travessia padrão de 128 m.

## Modelo e integração

A grade padrão tem 256 células de 4 km sobre o mundo de 64 km. O construtor também aceita células de 2 ou 8 km e uma escala de latitude virtual de 0 a 1,5. A base deriva de altitude, relevo, umidade geográfica e influência marítima. O pico térmico diário ocorre em torno das 15 h. Altitude, sombra e proximidade da água refinam a amostra para a flora. Os campos estáticos de floresta e deserto continuam definindo a geografia inicial.

A agenda processa horas lógicas em lotes com 200 µs de orçamento de partida. A troca de buffers publica só horas completas. Os fluxos entre vizinhos de borda fechada são compensados entre si. Um reservatório simplificado de umidade recebe evaporação marítima e fontes terrestres parametrizadas por habitat e precipitação recente. A condensação retira umidade e é expressa em mm/h com uma escala calibrável. Chuva recente usa uma média exponencial com constante de 96 horas. Frentes e oito tipos de evento recebem centro, deslocamento, duração e intensidade a partir da seed e do instante lógico. Relevo a barlavento reduz o limiar de condensação.

Os lagos recebem chuva e evaporação da sua região. A resposta do escoamento tem constante de 150 minutos lógicos no modo climático. Os controles de precipitação e evaporação da aba Hidrologia funcionam como multiplicadores. A terra usa disponibilidade hídrica normalizada para a ecologia. O cálculo atmosférico trata as fontes de evaporação como aproximações, com unidades próprias de balanço interno. A contabilidade volumétrica integral entre solo, atmosfera e bacias continua pendente. Os rios renderizados perto do explorador compartilham a forçante lagada local.

As estações usam o calendário configurável do relógio e curvas contínuas para temperatura, época chuvosa e trajetória solar. O DNA fenológico deriva da identidade de cada espécie e controla germinação, crescimento, reprodução, dormência e retenção de folhas. Plantas individuais próximas têm pequenas diferenças de fase. Seus materiais reaproveitam máscaras genéticas e mudam pigmentação e cobertura. A vegetação em lotes reflete biomassa e cobertura e recebe vento e matiz no shader. Espécies que dispersam pelo vento têm maior probabilidade de enviar sementes na sua direção.

## Uso e saves

**F1 → Clima** mostra temperatura, umidade, chuva, vento, nebulosidade, evaporação, pressão, calendário, evento, média recente, custo e atraso. As nove camadas podem ser inspecionadas no mapa. Cada espécie do catálogo pode ser examinada em um ensaio de seca, chuva intensa, calor ou frio. O ensaio mostra índices fenológicos e forçante hídrica. Os botões de salto pedem confirmação antes de alterar o relógio.

O botão **Aplicar prévia aqui** usa o cenário selecionado para renderizar o clima na área do explorador. **Restaurar clima natural** encerra a prévia. O relógio, os dados salvos, a flora e a hidrologia seguem o clima natural também durante a prévia. **Ir até esse clima** visita o centro da célula climática mais próxima que atende à seleção no momento da busca. **Sem chuva** também permite destinos nublados. Se nenhuma célula corresponder, o laboratório exibe uma mensagem. Para visitar uma coordenada específica, marque-a no mapa da aba e use **Ir ao ponto marcado no mapa**. O teleporte encerra a prévia e aplica imediatamente as condições do destino.

O save versionado de cada mundo guarda a hora publicada, a meta pendente e dois buffers da atmosfera. Os eventos são reconstruídos pela seed e pelo instante. Jogos existentes inicializam a primeira grade na data salva. Saltos grandes usam intervalos de 6 ou 24 h. A flora descarregada combina essa aproximação, as estações históricas e a média climática recente. Uma série completa de todas as horas faria a memória e o tempo de recuperação crescerem com a idade do mundo.

As medições distinguem o custo da lógica e o dos efeitos. `Medir.ps1 -Perfil Leve -Ceu -Clima` fixa a câmera para as vistas de céu limpo, chuva leve, chuva intensa, neblina e vento forte. Esses estados são controlados pelo roteiro. A etapa de avanço temporal mede a grade dinâmica.

## Validação e desempenho

`Testar.ps1 -Rapido -Grafico` passou. A verificação headless usa cinco seeds, avança 1, 10 e 100 anos em uma grade compacta, compara resultados entre orçamentos de fatia, verifica conservação dos fluxos, recarga de estado, respostas fenológicas e atraso do escoamento. A auditoria anterior de hidrologia e a suíte de 45 cenários ecológicos também passaram. O teste em janela conferiu a publicação do mapa climático e o isolamento do ensaio de chuva. A versão final completou a suíte em 123,51 s.

Uma execução adicional headless na seed 28491 avançou a grade padrão de 256 células por 1, 10 e 100 anos em 73,05 s. Em cada marco, as 256 células mantiveram chuva e umidade dentro dos intervalos esperados, temperatura e vento finitos, e estado idêntico após recarga. Essa execução isolou a grade atmosférica. A validação secular integrada da flora e da água no mapa inteiro continua pendente.

Medição a 1280 × 720 no perfil Leve, Godot 4.7.2 Compatibility, Intel Core i5-1235U, Intel UHD OpenGL 3.3 (32.0.101.7088), Windows 11 e 16 GB. Seed 28491, raio três e sombras ativas. A travessia de 128 m usa a mesma rota em ambas as versões.

| Vista | FPS antes → depois | p95 antes → depois (ms) | p99 antes → depois (ms) |
| --- | ---: | ---: | ---: |
| Floresta | 117,44 → 120,19 | 9,24 → 9,04 | 16,39 → 9,38 |
| Deserto | 119,47 → 120,22 | 9,29 → 9,00 | 10,90 → 9,35 |
| Transição | 119,47 → 118,46 | 8,80 → 9,43 | 12,27 → 13,79 |
| Travessia | 115,62 → 118,94 | 10,70 → 9,35 | 15,27 → 13,09 |

O pico residente passou de 455,6 para 480,9 MiB no roteiro ampliado. A geração média dos 98 chunks da travessia foi 88,29 ms na base e 58,43 ms na revisão. A colisão esteve disponível nas 76 amostras. Variações de carga e a duração adicional do roteiro influenciam os resultados.

| Cenário a 720p | FPS | p99 (ms) | CPU / GPU do viewport (ms) |
| --- | ---: | ---: | ---: |
| Céu limpo | 119,56 | 9,88 | 1,51 / 5,12 |
| Chuva leve | 120,21 | 9,81 | 1,44 / 4,96 |
| Chuva intensa | 119,90 | 10,12 | 1,45 / 4,73 |
| Neblina | 120,23 | 9,50 | 1,37 / 5,29 |
| Vento forte | 120,17 | 9,36 | 1,40 / 5,46 |
| Margem | 118,21 | 14,29 | 2,42 / 4,97 |
| Salto de 120 dias | 116,03 | 15,27 | 2,30 / 4,63 |

No salto de 120 dias, a fatia climática atingiu 0,622 ms, com picos de 0,722 ms na água e 3,994 ms na flora em toda a passagem. Após dez segundos, a atmosfera ainda tinha 66.226 minutos lógicos pendentes, cerca de 46 dias. A meta de 0,20 ms é um orçamento de início de trabalho e foi excedida. O ritmo da recuperação de saltos longos ainda precisa de ajuste.


## Evidências visuais

As capturas de [céu limpo](screenshots/clima_comparacao_limpo.png) e [chuva](screenshots/clima_comparacao_chuva.png) usam a mesma câmera e seed. A captura do [laboratório](screenshots/clima_laboratorio.png) mostra o estado natural da região naquele horário. O indicador de FPS das capturas é instantâneo. A tabela usa janelas de medição próprias. O custo sazonal está incluído nas medições da atmosfera e da projeção solar.
