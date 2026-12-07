# Integração dos sistemas ambientais

```mermaid
flowchart TD
  Receita --> Geografia & Catalogo
  Relogio --> Estacoes --> Clima
  Geografia --> Clima & Hidrologia & Streaming
  Clima --> Hidrologia & Celulas
  Hidrologia -->|margens e inundação| Celulas
  Catalogo --> Celulas
  Celulas --> Renderizacao & Recursos & Diario
  Streaming --> Renderizacao
  Hidrologia --> Renderizacao & Diario
  Clima --> Diario
```

| Área | Entrada → saída | Ciclo e retenção |
| --- | --- | --- |
| Geração e streaming | Seed, posição e geografia → chunks, colisão e natureza | Lotes durante exploração, janela limitada e cena finita de referência. |
| Renderização | Chunks, arte, clima e população → imagem | MultiMesh e LOD independentes do estado ecológico. |
| Materiais | Receita, arte e tecido → texturas e materiais | Geração por demanda. Até oito bancos botânicos, 18 malhas e quatro pedidos. |
| Hidrologia | Relevo, escoamento e clima → superfícies e volumes | Geração regional em worker; volume na thread principal. |
| Flora e DNA | Catálogo, solo e atmosfera → habitat e desenvolvimento | Definições compartilhadas e morfologia independente dos estoques. |
| Tempo | Delta e velocidade → minutos inteiros | Relógio da sessão, gravado no runtime. |
| Flora contínua | Célula, clima e sementes → coortes e remessas | Células de 32 m, cache de 81 e retomada aproximada. |
| Geografia | Receita e posição → relevo, litoral, ecótono e arredores | Campo global determinístico, compartilhado com o atlas regional. |
| Agendador | Minuto, dependências e prioridades → fatias e telemetria | Até 16 tarefas. Streaming e upload gráfico têm orçamentos próprios. |
| Clima | Geografia, estado anterior e estação → amostras | Publica a grade por lote e comprime históricos longos. |
| Estações | Calendário e latitude → fase, dia e temperatura | Funções sem relógio próprio. |
| Solo e nutrientes | Perfil, chuva, neve, degelo, raízes e resíduos → estoques em duas camadas | Passo da célula, persistido no diário. A recarga capilar de lago usa o volume da bacia. |
| Recursos biológicos | Coorte, tecidos e fenologia → consultas e retirada | Tecidos pertencem à biomassa; mapas somam células residentes. |
| Catálogo global | Seed e linhagem → IDs, habitats e variantes | Índice compartilhado e cache de até 32 regiões. |

[Propriedade](DATA_OWNERSHIP.md) · [Ordem temporal](SIMULATION_PIPELINE.md) · [Validação](WORLD_STABILITY_2.md)
