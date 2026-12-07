# Etapa 15 — Biomas regionais no mundo jogável

O jogo abre com a receita regional vigente. Se o último save ativo usar uma receita anterior, a primeira abertura prepara a versão atual com a mesma seed, dimensões, posição em terra firme e horário. A geografia mudou, então o clima, a hidrologia e a ecologia passam a usar o estado inicial da nova receita. Se a posição a pé ficar no mar, o jogador começa na Floresta Baixa. O save anterior continua disponível na lista com seu WorldID de origem. Em **F1 → Biomas**, escolha um destino e clique em **Viajar para o bioma selecionado**. [Reformulação visual e galeria comparativa](BIOME_VISUAL_OVERHAUL.md)

A tecla **M** mostra a cor do bioma dominante em cada ponto e a legenda dos 12 biomas. O mundo continua misturando relevo, vegetação e pigmentos nas transições. O mapa dos saves anteriores mantém a aparência clássica, identificada pelo título. [Mapa regional no jogo](screenshots/phase15/mapa_biomas.png)

## Geração e integração

O manifesto fixa a versão regional. A seed determina a posição e o contorno das províncias, e a grade de 65 × 65 amostras interpola os pesos em coordenadas globais. Relevo, clima, solo e pigmentos usam esses pesos. A hidrologia calcula o escoamento sobre o relevo regional e o streaming usa o bioma dominante para distribuir as formas vegetais. O laboratório seleciona destinos no interior de cada região e verifica a superfície depois da geração dos chunks.

A flora regional deriva 1.000 definições da seed, com IDs preservados para as 200 espécies anteriores. A seed 28491 produziu 20 famílias e 94 gêneros. A região influencia o porte e os custos de nutrientes de espécies gigantes, a tolerância ao frio e a distribuição de pigmentos e estruturas emissivas. As variedades continuam derivadas de linhagem, e os ecótipos dependem do habitat. Afinidades descrevem potencial de habitat. A flora residente depende de altitude, água, clima, solo e histórico local. As formas de cenário mais frequentes usam variantes de malha compartilhadas e LOD.

Solos frios armazenam precipitação sólida e devolvem água no degelo. Lagos registram cobertura de gelo e ajustam evaporação. O solo da margem retira água do volume da bacia ao receber recarga capilar. O passo ambiental mantém as assinaturas de clima e solo regionais mesmo quando a câmera viaja.

## Travessia 3D

Seed 28491, perfil Leve, Godot 4.7.2 Compatibility. Os destinos usam o botão do laboratório, com espera pela publicação do chunk e da colisão. As cenas da Floresta Luminescente incluem o ajuste de emissão da build `0b5c09e`. As demais capturas usam `377774a`.

| Bioma | Área terrestre | Afinidades | Identidade | Captura |
| --- | ---: | ---: | --- | --- |
| Floresta Baixa | 5,3% | 499 | Copas arredondadas sobre colinas gramadas e clareiras | [Cena](screenshots/phase15/bioma_01.png) |
| Grande Deserto | 15,3% | 224 | Escarpas quentes, cristas arenosas, cactos e vegetação seca | [Cena](screenshots/phase15/bioma_02.png) |
| Floresta Equatorial | 6,9% | 240 | Dossel úmido de camadas sobrepostas e vegetação de folhas largas | [Cena](screenshots/phase15/bioma_03.png) |
| Floresta Tropical | 6,0% | 546 | Palmeiras e copas largas em clareiras quentes | [Cena](screenshots/phase15/bioma_04.png) |
| Floresta dos Titãs | 7,7% | 420 | Árvores de grande porte com raízes expostas e plantas sob o dossel | [Cena](screenshots/phase15/bioma_05.png) |
| Floresta Temperada | 12,2% | 422 | Bosque de caducifólias com variação sazonal de cores | [Cena](screenshots/phase15/bioma_06.png) |
| Floresta Boreal | 8,9% | 308 | Coníferas e tons frios com neve sazonal | [Cena](screenshots/phase15/bioma_07.png) |
| Tundra Glacial | 6,8% | 225 | Terreno aberto e frio com vegetação rente ao chão | [Cena](screenshots/phase15/bioma_08.png) |
| Cordilheiras Alpinas | 12,5% | 217 | Encostas altas e rochosas com coníferas esparsas | [Cena](screenshots/phase15/bioma_09.png) · [Nevasca controlada](screenshots/phase15/bioma_09_nevasca_controlada.png) |
| Savana Dourada | 11,9% | 248 | Gramíneas douradas e árvores largas e espaçadas | [Cena](screenshots/phase15/bioma_10.png) |
| Pântano Ancestral | 4,8% | 240 | Baixadas úmidas, árvores de raízes arqueadas e juncos em água rasa | [Cena](screenshots/phase15/bioma_11.png) |
| Floresta Luminescente | 1,6% | 383 | Copas azuladas e estruturas luminosas em árvores e flores | [Dia](screenshots/phase15/bioma_12.png) · [Noite](screenshots/phase15/bioma_12_noite.png) |

Área estimada pelas 4.811 amostras em terra do atlas. Uma espécie pode ter afinidade com mais de um bioma. Mapas das seeds [3](screenshots/phase15/atlas_3.png), [19](screenshots/phase15/atlas_19.png), [28491](screenshots/phase15/atlas_28491.png), [63827](screenshots/phase15/atlas_63827.png) e [930758057](screenshots/phase15/atlas_930758057.png).

## Cobertura e limites

Na Floresta Luminescente, os cogumelos têm chapéus turquesa e violeta com emissão noturna. Samambaias com frondes luminosas aparecem em grupos no sub-bosque, enquanto as flores luminosas são mais frequentes nas clareiras. Os modelos compartilham materiais e usam os níveis de detalhe existentes. [Cogumelos às 23h na seed 28491](screenshots/phase15/bioma_12_cogumelos.png)

O roteiro `./Medir.ps1 -Perfil Leve -Luminescencia` mede 10 segundos na Floresta Luminescente às 23h. Em Godot 4.7.2 Compatibility a 1280 × 720 na Intel UHD, com raio 3 e sombras ligadas, registrou 105,52 FPS de média, 47,53 FPS no 1% low, p95 de 16,51 ms, p99 de 19,57 ms e pico de 514,3 MiB de RAM residente. Outra janela do jogo estava aberta durante a medição. O roteiro mede o resultado atual no bioma.

- O atlas verifica continuidade e conectividade em cinco seeds. O teste integrado consulta destinos terrestres para os 12 biomas em 141 seeds e testa a persistência lado a lado das duas receitas.
- A visita automatizada abre a cena real, verifica os 12 destinos, as formas vegetais de assinatura, a emissão à noite e a projeção de flocos durante uma nevasca controlada. A acumulação e o degelo têm verificação headless separada.
- As áreas-alvo orientam a geração. Proporções e quantidade de espécies associadas ainda se afastam do alvo em algumas regiões. A exposição simultânea de espécies residentes é bem menor que a lista de afinidades.
- A emissão do cenário usa materiais compartilhados e o relógio do mundo. Ela ilumina as próprias estruturas das plantas. O genoma atual guarda intensidade e pigmento, com custo simplificado em nutrientes e reprodução. Os modos especializados por idade, floração e saúde e a lista completa de tecidos fantásticos ainda requerem implementação.
- A conservação foi verificada na transferência local entre lago e solo. Fechar o ciclo volumétrico entre precipitação, rios, lagos e lençol, validar a longevidade da flora com os 12 biomas e medir a exploração prolongada seguem como critérios de aprovação técnica.
- O ensaio diagnóstico de 100 anos em 12 células isoladas da seed 28491 integra `./Testar.ps1 -Prolongado`. Ele usa passos de 30 dias, perfis climáticos regionais e a curva sazonal. A tundra chegou a acumular 67.566 mm de água equivalente em neve. O estoque local agora tem teto de 1.200 mm e contabiliza separadamente o excedente sólido exportado. A destinação desse excedente no restante da bacia ainda depende do balanço global.
- O mesmo ensaio terminou com uma a três coortes em 11 parcelas e nenhuma na parcela de tundra. A cobertura visual inicial persistente usa o perfil regional. A estabilidade ecológica exige teste em regiões conectadas, com migração e histórico atmosférico completo.

## Desempenho

Execução de 07/12/2026 em Windows 11, Intel Core i5-1235U, Intel UHD com driver 32.0.101.7088, 16 GB e Godot 4.7.2 Compatibility. Perfil Leve, 1280 × 720, sombras ligadas, raio 3 e seed 28491. Marco A clássico com `./Medir.ps1 -Perfil Leve -Ceu -Solo -Fundacao`. Mundo regional com `./Medir.ps1 -Perfil Leve -Regional -Solo`, build `377774a`.

| Medida | Clássico | Regional |
| --- | ---: | ---: |
| Travessia de 128 m, FPS médio / 1% low | 115,48 / 53,29 | 114,63 / 60,42 |
| Travessia, p95 / p99 | 10,77 / 16,02 ms | 12,22 / 15,92 ms |
| Geração média | 62,07 ms em 98 chunks | 70,61 ms em 216 chunks |
| Solo durante avanço de 14 dias, p95 / pico ambiental | 2,263 / 8,924 ms | 2,759 / 7,012 ms |
| RAM residente de pico no roteiro completo | 511,8 MiB | 580,6 MiB |

O roteiro regional mede floresta, deserto, transição, uma travessia contínua de 128 m em direção ao deserto e o avanço de 14 dias. Os terrenos, pontos de partida e etapas extras diferem no Marco A. A média e o 1% low da travessia curta cumpriram as metas, com quadros isolados abaixo de 60 FPS. Houve fila de 12 chunks no fim da travessia e o passo ambiental ainda excedeu 2 ms no avanço temporal.

Base do Marco A em `biome-expansion-audit-base`. [Histórico de estabilidade](WORLD_STABILITY_REPORT.md) · [Comandos de regressão](TESTING.md)
