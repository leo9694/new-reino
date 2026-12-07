# Preparação da etapa 15

O atlas experimental prepara a macrogeografia do Marco A. Ele amostra 12 perfis, calcula transições e produz mapas sem instanciar chunks. O mundo jogável continua com Floresta Baixa e Deserto. A expansão definitiva depende da aprovação da fundação.

## Atlas e relevo experimental

A seed gira o eixo climático, desloca centros regionais e deforma as fronteiras em baixa frequência. A distância aos centros recebe um peso relacionado à área-alvo. Áreas vizinhas contribuem com pesos contínuos normalizados, usados para misturar clima-base, elevação e amplitude. O envelope continental reaproveita a geografia existente. Altitude e proximidade costeira corrigem temperatura e umidade no modelo experimental. Precipitação orográfica, drenagem e formas de relevo específicas ainda dependem da integração com os geradores do mundo.

| Perfil | Cor do atlas | Área-alvo | Seed 28491 |
| --- | --- | ---: | ---: |
| Floresta Baixa | `#699765` | 9% | 5,2% |
| Grande Deserto | `#d39e62` | 16% | 13,5% |
| Floresta Equatorial | `#276952` | 14% | 5,0% |
| Floresta Tropical | `#438b54` | 10% | 4,0% |
| Floresta dos Titãs | `#36584f` | 5% | 9,3% |
| Floresta Temperada | `#97a962` | 10% | 13,4% |
| Floresta Boreal | `#507e76` | 10% | 7,9% |
| Tundra Glacial | `#c5dfeb` | 7% | 6,2% |
| Cordilheiras Alpinas | `#858fad` | 7% | 15,4% |
| Savana Dourada | `#c3ae61` | 7% | 12,7% |
| Pântano Ancestral | `#74754c` | 3% | 7,1% |
| Floresta Luminescente | `#7399c6` | 2% | 0,2% |

A participação territorial é calculada sobre as amostras terrestres pelo perfil de maior peso. As imagens misturam as cores nas transições. Os pesos atuais produzem regiões contínuas nas cinco seeds verificadas, com desvios relevantes das áreas-alvo. A métrica de conectividade mede se pelo menos 85% das amostras do perfil pertencem à mesma região e exige ao menos dez amostras terrestres por perfil. A validação mede cobertura geométrica e gradientes ambientais. Viabilidade ecológica e participação territorial arbitrária por seed continuam em aberto.

## Validação

O teste roda o atlas em 96 × 96 amostras por seed. Verifica repetibilidade, diferenças entre seeds, continuidade a 64 m, pesos normalizados, extensão das regiões dominantes e diferenças entre clima desértico, floresta úmida, tundra, montanhas e pântano. A primeira configuração perdeu a Floresta Luminescente em cinco seeds. Ajustar a influência territorial e mover o centro do pântano para o interior recuperou todas as regiões na amostra.

Mapas procedurais de teste: [3](screenshots/biomas_regionais_3.png), [19](screenshots/biomas_regionais_19.png), [28491](screenshots/biomas_regionais_28491.png), [63827](screenshots/biomas_regionais_63827.png) e [930758057](screenshots/biomas_regionais_930758057.png).

O atlas entra em `Testar.ps1 -PerfilSuite QUICK`. Para exportar imagens pelo script Godot `res://tests/test_regional_biome_atlas.gd`, passe `--atlas-output=res://.godot/phase15/maps` após o separador `--`. As imagens versionadas ficam fora da importação do Godot.

## Contratos para integração

O atlas mantém uma versão experimental própria. Os manifestos, IDs, shaders e sistemas de streaming, solo, clima e hidrologia existentes conservam o caminho de produção. Uma receita futura deverá fixar a versão da macrogeografia antes de gravar o mundo. Relevo consolidado deverá preceder drenagem e fundação da flora. A identidade estática do bioma e a superfície sazonal terão proprietários distintos. [Matriz existente](DATA_OWNERSHIP.md)

## Gate da fundação

A regressão QUICK passou nos seis roteiros com o atlas, e INTEGRATION passou em cinco roteiros do checkpoint. Cada auditoria do atlas, incluindo 9.216 amostras e verificações de conectividade, levou entre 57,8 e 103,8 ms na execução headless da suíte. A medição inclui a atividade das ferramentas no computador e descreve o teste isolado, sem custo para os frames do jogo.

O benchmark de 07/12/2026 usa Godot 4.7.2 Compatibility, Intel Core i5-1235U, Intel UHD, 16 GB de RAM, perfil Leve a 1280 × 720, seed 28491, raio 3 e sombras. O comando é `Medir.ps1 -Perfil Leve -Ceu -Solo -Fundacao`. O atlas experimental fica fora do runtime medido.

| Medida do mundo atual | Resultado |
| --- | ---: |
| Travessia de 128 m, média / 1% low | 115,48 / 53,29 FPS |
| Travessia, p95 / p99 | 10,77 / 16,02 ms |
| Geração média de 98 chunks | 62,07 ms |
| Salto de 120 dias, p95 / pico ambiental | 3,169 / 5,818 ms |
| Salto de 120 dias, atraso máximo após 12 s | 29 dias |
| Solo vivo, p95 / pico ambiental | 2,263 / 8,924 ms |
| RAM residente de pico | 511,8 MiB |

O 1% low ficou abaixo de 60 FPS e o salto ainda excedeu 2 ms. O balanço volumétrico atmosfera–solo–bacias continua em aberto e o ensaio secular ainda cobre parcelas, sem evidência de estabilidade da diversidade no mundo inteiro. O checkpoint Git desta auditoria é `biome-expansion-audit-base`. [Estabilização 2.0](WORLD_STABILITY_2.md)
