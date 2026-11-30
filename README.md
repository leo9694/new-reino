# Procedural World Engine

Primeira demonstração da Fase 01. Explore um terreno de 256 × 256 m com colinas, depressões, colisão, céu procedural e iluminação direcional. A cena roda offline com Godot 4.7.2 Standard e o renderizador Compatibility.

## Iniciar no Windows

Abra **Iniciar.cmd** com dois cliques. O arquivo executa `Iniciar.ps1` e abre a demonstração na Godot portátil. Em outro computador, execute `tools\Preparar.ps1` uma vez para baixar a versão oficial da Godot. O Git é usado no desenvolvimento.

| Controle | Ação |
| --- | --- |
| WASD e mouse | Caminhar e olhar |
| Espaço e Shift | Pular e correr |
| Esc e clique na cena | Liberar e recapturar o mouse |
| F1 | Abrir ou fechar o laboratório |
| F2 | Alternar a câmera livre |
| Espaço e Ctrl em voo | Subir e descer |

No laboratório, ajuste seed, altura, frequência e oitavas e clique em **Regenerar ambiente**. **Seed aleatória** e **Restaurar** aplicam a alteração diretamente. A regeneração e o retorno do voo à caminhada reposicionam o explorador no ponto inicial. Ao cair pela borda, ele retorna ao ponto inicial após descer abaixo do mapa.

## Desenvolvimento

| Comando PowerShell | Uso |
| --- | --- |
| `.\Iniciar.ps1 -Editor` | Abrir o editor Godot |
| `.\Iniciar.ps1 -Resolucao 960x540` | Rodar em outra resolução |
| `.\tools\Verificar.ps1` | Conferir hardware e ferramentas |
| `.\Testar.ps1` | Rodar os testes automatizados |
| `.\Medir.ps1` | Medir a cena com renderização gráfica |

Consulte [arquitetura](docs/ARCHITECTURE.md), [algoritmos](docs/ALGORITHMS.md), [direção artística](docs/ART_DIRECTION.md), [medições](docs/PERFORMANCE.md) e [próximas etapas](docs/ROADMAP.md).
