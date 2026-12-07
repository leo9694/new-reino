# Etapa 15C — Ambientes submersos e ecótonos

## Auditoria inicial

Base de trabalho `252fbf2`. A versão de dois biomas usava calor e umidade contínuos para calcular aridez, com interpolação suave e seleção probabilística da flora. Na expansão regional, relevo e clima já recebiam médias do atlas, mas o lote de terreno usava a textura de uma única região e o espalhador escolhia o vencedor no ponto. A fronteira podia trocar várias decisões no mesmo lugar.

O ambiente submerso já consultava a geometria de rios, lagos e mar para ativar a câmera. O nevoeiro era idêntico em toda água. A flora aquática genética existia no catálogo, porém a projeção de representantes excluía células inundadas. A etapa usa o atlas, a superfície hidráulica, o substrato e as coortes existentes como donos dos dados.

O balanço volumétrico entre todos os sistemas, a recuperação da diversidade em redes conectadas e o orçamento dos piores quadros seguem como critérios de aprovação. [Referência da etapa 15B](PHASE_15B.md)

## Exploração e laboratório

Abra **F1 → Água e ecótonos**. Use **Mergulhar na água mais próxima** em uma área com água publicada ou **Mergulhar no oceano** para ir à plataforma marinha. A câmera livre de **F2** permite subir até a superfície. O painel exibe a profundidade da coluna, o substrato, a corrente, a transparência, a salinidade, o oxigênio e os recursos das populações da célula ativa. **Viajar à fronteira mais próxima** leva a um ecótono do atlas e o painel mostra o percentual de cada influência. O comparador **F1 → Pintura** conserva a câmera para avaliar solo e vegetação com o acabamento alternativo.

## Ecótonos e substratos

O atlas pré-calcula influências em uma grade de 65 × 65 e deriva as adjacências das regiões da própria seed. A consulta interpola células vizinhas e admite encontros múltiplos. A seleção de materiais por chunk usa as três maiores contribuições da sua vizinhança. Cada par tem largura derivada das diferenças ambientais, com ajustes para montanhas, pântanos e deserto com savana. O solo molhado responde à hidrologia e a mistura de flora pondera inclinação, umidade, afinidade genética e cobertura. Atmosfera, terreno e água recebem os pesos em coordenadas globais.

O terreno usa as receitas procedurais compartilhadas de areia, terra e ardósia abaixo da água. O gerador de materiais produz um mapa de 64 × 64 com mipmaps e quatro canais de relevo para ondulações, silte, cascalho e colônias orgânicas. A mistura responde à profundidade, ao tipo de leito e à cobertura. O renderizador usa a geometria de água produzida pelo gerador hídrico, pigmentação e caustics aproximadas. A câmera submersa adota neblina, luz ambiente e cor conforme o habitat. O gelo do lago inspecionado filtra a luz. O shader das plantas recebe a corrente local por instância MultiMesh, calculada durante a geração. Uma deriva fraca dá movimento à vegetação em água parada.

## Perfis de habitat

| Área | Comunidade e leito predominantes |
| --- | --- |
| Floresta Baixa | Gramíneas e caules, musgo e areia clara |
| Grande Deserto | Algas filamentosas esparsas, rosetas e oásis minerais |
| Equatorial | Lâminas largas, caules emergentes e matéria orgânica |
| Tropical | Flores, rosetas e folhas flutuantes, sobre areia pigmentada |
| Titãs | Macroalgas altas e formas espiraladas, fundo orgânico |
| Temperada | Gramíneas, folhas flutuantes, emergentes e musgo |
| Boreal | Gramíneas, filamentos e musgos escuros |
| Tundra | Filamentos e musgos esparsos, minerais frios e gelo |
| Alpina | Filamentos, rosetas e gramíneas entre cascalho e minerais |
| Savana | Gramíneas e emergentes sobre fundo arenoso |
| Pântano | Caules, musgo e folhas flutuantes em silte turvo |
| Luminescente | Espirais, musgos, flores, formas emissivas e cristais |
| Costa e oceano | Mistura costeira com a região próxima e macroalgas, lâminas, filamentos e espirais onde há luz e salinidade suficientes |

O catálogo conserva os 1.000 IDs existentes. Foram adicionadas **zero espécies**. As espécies aquáticas existentes receberam tolerâncias de profundidade, salinidade e corrente, forma e grupo funcional. Temperatura, luz, oxigênio, nutrientes e capacidade de fixação influenciam a aptidão. O solo e as coortes existentes fazem o balanço de crescimento, mortalidade, decomposição e recursos. As malhas decorativas de fundo respondem à mesma coluna e à luz, enquanto a biomassa consultável pertence às coortes. Mudanças de nível deslocam folhas flutuantes e ocultam plantas decorativas onde o leito seca. O save guarda a condição hídrica local em campos opcionais e regenera as influências do atlas com a seed.

## Testes de ecologia e continuidade

- Cinco seeds (`-1252060816`, `3`, `19`, `28491` e `63827`) passaram no teste de ecótonos, habitats, congelamento, salinidade e persistência. Por seed, a amostragem registrou de 21 a 25 pares fronteiriços e de 236 a 305 posições com três ou mais influências relevantes. As curvas de todas as combinações foram verificadas por simetria e largura positiva.
- Em duas cópias da mesma parcela marinha, 104 passos semanais reproduziram o mesmo estado. As coortes costeiras inundadas terminaram com 0,85–1,07 kg/m² de biomassa. As submetidas à seca perderam a biomassa. O teste detectou que a costa rasa era doce demais para algas marinhas. A faixa de salinidade foi corrigida e os cinco casos foram repetidos.
- A regressão `Testar.ps1 -Rapido` passou nas revisões `73c314d` e `f4a5ebe`. O ensaio incluiu 141 seeds do mundo regional, ensaios de 100 anos, streaming, saves e auditoria de 37 chunks hídricos, com 11.806 faces e 6.607 pontos de lagos profundos. O teste específico foi repetido após adicionar a verificação de degelo e de determinismo das texturas.

## Validação visual

Capturas do mundo jogável com Godot 4.7.2 Compatibility, Intel UHD, 1280 × 720, perfil Leve, seed `-1252060816`.

| Registro | Cena |
| --- | --- |
| Doze biomas | [Galeria dos perfis submersos](screenshots/phase15c/galeria-submersa.jpg), capturada com raio 1 em todos os destinos |
| Floresta Luminescente | [Superfície](screenshots/phase15c/luminescente-superficie.png), [submersa de dia](screenshots/phase15c/luminescente-dia.png) e [à noite](screenshots/phase15c/luminescente-noite.png) |
| Oceano | [Plataforma oceânica](screenshots/phase15c/oceano.png) |
| Pântano Ancestral | [Leito turvo](screenshots/phase15c/habitat-10.png) e comparação entre [15B](screenshots/phase15c/pantano-antes.png) e [15C](screenshots/phase15c/pantano-depois.png) |
| Tundra Glacial | [Lago da tundra](screenshots/phase15c/habitat-07.png) e [vista por baixo do gelo](screenshots/phase15c/tundra-sob-gelo.png), após 28 h de frio controlado a −14 °C no modelo hídrico |
| Ecótono terrestre | [Entrada](screenshots/phase15c/ecotone-1.png), [centro](screenshots/phase15c/ecotone-2.png) e [saída](screenshots/phase15c/ecotone-3.png) de uma travessia contínua, com 180 m entre cada ponto |
| Encontro triplo | [Três influências no mesmo vale](screenshots/phase15c/ecotono-triplo.png), aproximadamente 34%, 33% e 33% |
| Rio em ecótono | [Canal em fronteira regional](screenshots/phase15c/rio-na-fronteira.png), com mistura de flora e pigmentação nas margens |

As capturas distinguem a água fria da tundra do leito turvo do pântano, e mostram a emissão noturna de flora aquática da Floresta Luminescente. Os perfis continuam com contraste e densidade distintos, incluindo fundos oceânicos escuros e esparsos. Na primeira tentativa, um parâmetro de shader compartilhado esgotou o limite de instâncias do Compatibility. A corrente passou para os dados do próprio MultiMesh. O roteiro de mergulho, saída e ecótono repetiu com zero falhas e registrou 102 exemplares de flora submersa no entorno da Floresta Luminescente. A renderização reutiliza o lote de clima para partículas de suspensão, com até 48 partículas próximas da câmera.

A comparação do pântano usa XZ `(-20996, 2988)`, altura de câmera `-9,87 m`, cerca de `0,60 m` abaixo da superfície, a mesma orientação e raio 2 para os dois builds. A rocha e o relevo de referência mantêm a posição. A revisão mostra sedimento esverdeado, vegetação apoiada no leito e partículas de suspensão.

A galeria dos 12 destinos passou com zero falhas, do pântano raso a um lago alpino de 21,11 m. As imagens confirmam contrastes de substrato, cor e cobertura. Lagos profundos e oásis têm vegetação mais esparsa. Algumas margens permanecem angulares quando vistas de perto, especialmente junto de rochas grandes e saliências do leito.

## Desempenho

Roteiro `Medir.ps1 -Perfil Leve -Regional -Seed -1252060816 -PreparacaoSegundos 110`. Windows 11, i5-1235U, Intel UHD, 16 GB, resolução interna e janela de 1280 × 720, raio de três chunks e sombras ativas. A travessia percorre 128 m em 15 s. A medição 15B é a última revisão publicada naquela etapa. As duas medições 15C foram iniciadas em `73c314d` e `294bcc2`. O campo `build` do relatório automatizado registra o commit no momento da exportação.

| Medida | 15B | 15C, teste 1 | 15C, teste 2 |
| --- | ---: | ---: | ---: |
| FPS médio em travessia | 101,22 | 86,68 | 66,54 |
| 1% low | 36,17 FPS | 29,59 FPS | 20,72 FPS |
| p95 / p99 em travessia | 15,14 / 22,44 ms | 16,85 / 29,23 ms | 20,32 / 40,93 ms |
| Geração média de 210 chunks | 205,75 ms | 231,55 ms | 268,56 ms |
| Pico de RAM residente | 606,6 MiB | 619,4 MiB | 626,1 MiB |
| p99 ambiental em travessia | 2,71 ms | 3,91 ms | 4,85 ms |
| Pico ambiental em travessia | 8,75 ms | 8,34 ms | 6,42 ms |

Os pontos fixos dos dois ensaios ficaram entre 104,63 e 116,76 FPS. A travessia teve zero amostras sem colisão em ambos. A fase ficou abaixo de 1 GB de RAM no perfil Leve e acima de 60 FPS de média na travessia. A variação das duas rodadas e os 1% lows registram quadros abaixo da meta. O orçamento ambiental experimental de 2 ms ficou acima do alvo no p99. O campo guarda máscaras compactas de adjacência para evitar amostragem de biomas sem influência e interpola por chunk quando seus quatro cantos pertencem à mesma célula do atlas.

A revisão `f121400` foi medida no mesmo percurso com `-Travessia`, que dispensa as três vistas fixas e reduz o aquecimento e o conjunto de chunks gerados antes do trecho. Registrou **95,32 FPS** de média, 30,51 FPS no 1% low, p95 de 15,48 ms, p99 de 27,02 ms e 602,1 MiB de RAM de pico. A geração média ficou em 203,64 ms em 63 chunks. O p99 ambiental foi de 2,96 ms e o pico de 7,05 ms. O roteiro teve colisão disponível nas 76 amostras. As diferenças de preparo impedem comparar diretamente a média de geração dos 63 chunks com a dos 210 nos ensaios completos.

No teste gráfico, dois trechos fixos de cinco segundos com a câmera submersa marcaram 77,30 FPS na Floresta Luminescente e 118,21 FPS na plataforma oceânica. O p95 / p99 foi de 19,29 / 22,45 ms no lago, com dois chunks pendentes, e de 11,87 / 14,01 ms no oceano, com a fila vazia. Esses números descrevem as duas vistas, com condições de geração e densidade visual diferentes.

O teste final do oceano confirmou a correção da faixa clara no limite de visão e registrou 120,41 FPS de média, p95 de 8,89 ms e p99 de 9,36 ms, com a fila vazia. O domo passa a usar a cor submersa, enquanto a superfície marítima distante converge para o mesmo tom.

## Pendências para o próximo gate

O balanço volumétrico global entre precipitação, neve, solo, bacias e oceano e a recuperação da diversidade em redes regionais de longo prazo continuam abertos. Os ensaios ecológicos desta etapa cobrem conservação local, parcelas e tolerância aquática, com execução isolada da renderização. Em travessia, o custo combinado de geração e ambiente ainda requer redução para sustentar a meta dos piores quadros.
