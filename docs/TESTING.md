# Testes do mundo procedural

Execute os comandos da raiz do projeto, no PowerShell. Os testes usam o executável local do Godot.

| Comando | Cobertura |
| --- | --- |
| `./Testar.ps1 -Rapido` | Regressões headless com amostragem reduzida nos testes que oferecem modo rápido |
| `./Testar.ps1 -Grafico` | Suíte headless completa e execução da cena com Compatibility |
| `./Testar.ps1 -Rapido -Regional -TempoGrafico 300` | Regressões headless e visita aos 12 biomas pela aba do laboratório, com colisão publicada e geometria procedural |
| `./Testar.ps1 -Persistencia` | Relógio, streaming, recarga, mundos independentes e depósitos de sementes |
| `./Testar.ps1 -Memoria` | Varredura completa de streaming, limites de retenção e crescimento da memória estática da Godot |
| `./Testar.ps1 -Prolongado` | Cinco seeds, nove condições até 100 anos e os cenários normal e deserto com rio até 1.000 anos em parcelas agregadas |
| `./Testar.ps1 -Hidrologia -Seed 28491` | Malhas, margens, profundidade, escorrimento e posicionamento de vegetação. Aceita também `-Chunk 'X,Z'` |
| `./Medir.ps1 -Perfil Leve -Ceu -Clima -Fundacao` | Cenas, travessia, cache, litoral, clima e saltos temporais |
| `./Medir.ps1 -Perfil Leve -Hidrologia` | Medição gráfica das regiões de rio, margem, lago e cachoeira encontradas pelo roteiro |
| `./Medir.ps1 -Perfil Leve -Ceu -Solo` | Travessia e avanço de 14 dias, com custo separado de solo e tecidos |
| `./Medir.ps1 -Perfil Leve -Regional -Solo` | Travessia contínua na receita regional, RAM residente e avanço de 14 dias |
| `./Medir.ps1 -Perfil Leve -Regional -Seed -1252060816 -PreparacaoSegundos 110 -ExploracaoMinutos 10` | Percurso de 10 minutos a 4 m/s por trechos, relógio acelerado, colisão, memória, caches e filas. A janela deve permanecer aberta. |

Os executores geram JSON e Markdown em `.godot/stability/reports`. Use `-Relatorio <diretório>` para guardar os resultados em outro local. Um erro da Godot, falha de uma asserção ou timeout retorna código diferente de zero e é registrado quando o processo de teste chegou a iniciar. O JSON guarda build, ambiente, versões, argumentos e saída de cada roteiro.

`-TempoGrafico 300` amplia apenas o limite externo do processo gráfico para 300 segundos. Os limites de progresso interno e as asserções continuam ativos.

Em **F1 → Desempenho**, valide o balanço de uma amostra de água e verifique a integração da sessão atual. Os botões de diagnóstico leem a sessão e executam cálculos isolados. Medições e verificações podem ser exportadas juntas. A comparação regional e os ensaios ficam em **Clima**, **Flora**, **Hidrologia** e **Geografia**.

`test_soil_resources.gd` verifica conservação local, recarga, decomposição, os 200 perfis por seed, consumo, recarga e estabilidade em cinco seeds. Com `-Prolongado`, os microcosmos de solo passam por 500 e 1.000 anos.

## Testes da flora genética global

`Testar.ps1 -Rapido -Grafico -CapturarGenoma -TempoGrafico 300` cobre o catálogo, os registros legados, o banco de sementes, a galeria e a diferença entre habitat potencial e população residente. `test_global_genome.gd` roda os cenários de 1, 10 e 100 anos em cinco seeds nos modos padrão, rápido e prolongado. O ensaio sintético usa até 10.000 definições em memória e mantém 4 e 24 coortes fixas para estimar o custo ecológico de cada cenário. [Escopo e resultados](GLOBAL_FLORA.md)

## Perfis da estabilização 2.0

Use `Testar.ps1 -PerfilSuite <perfil>`. Os atalhos anteriores continuam disponíveis.

| Perfil | Cobertura |
| --- | --- |
| QUICK | Terreno, relógio, agenda e fundação |
| INTEGRATION | Trânsito de sementes, chuva, seca, NPK, persistência, clima e auditoria hídrica |
| ECOLOGY | Parcelas, rede de células e testes de solo com pontos até 1.000 anos |
| PERFORMANCE | Roteiro gráfico comparável a 720p com travessia, costa, clima e saltos |
| SCALE | Seis tamanhos sintéticos de catálogo e doze condições de habitat |
| FULL | Todos os scripts headless e a cena Compatibility |

O roteiro `Medir.ps1 -Perfil Leve -EscalaGenetica` isola riqueza local e densidade no renderizador. Use `-ExploracaoMinutos 10`, `30` ou `60` para registrar métricas a cada minuto.

### Menu do laboratório

Em 1280 × 720, execute na raiz com Godot 4.7.2 Compatibility e a Intel UHD de referência.

```powershell
. ./tools/Godot.ps1
& $GodotConsole --path . --resolution 1280x720 --script res://tests/menu_smoke.gd -- --native-resolution
```

O teste abre as 20 seções, verifica largura, busca sem acento, modo compacto e Esc/F3/F1. As capturas vão para `.godot/menu-*.png`. A busca filtra nomes de seção e categoria. Enter abre o primeiro resultado. Recolher menu preserva a página e o botão ☰ restaura a lateral.

[Antes](screenshots/menu/menu-before.png) · [Depois](screenshots/menu/menu-after.png) · [Biomas](screenshots/menu/menu-Biomas.png) · [Compacto](screenshots/menu/menu-compact.png)
