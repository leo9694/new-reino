# Estabilização da fundação do mundo

## Marco A. Estado inicial

Checkpoint limpo `66915d9`, preservado pela tag `world-foundation-stabilization-base`. O roteiro inicial usa `Medir.ps1 -Perfil Leve -Ceu -Clima -Fundacao` em Godot 4.7.2, Compatibility, 1280 × 720. Cenas gráficas e testes headless usam instâncias isoladas de saves de jogadores.

| Etapa | Estado inicial e evidência disponível |
| --- | --- |
| 1. Geração e streaming | Existente. Testes de terreno, colisões, origem flutuante e carregamento finito. |
| 2. Renderização | Existente. Comparador Painterly, os dois biomas, sombras e testes gráficos. |
| 3. Materiais | Existente. Receitas procedurais, mipmaps, banco compartilhado e galeria. |
| 4. Água | Parcial. Lagos e rede foram testados. A escala do balanço interno e a influência da posição do explorador exigem auditoria. |
| 5. Flora e DNA | Existente. Catálogo de 200 espécies, testes de malhas, tecidos e coortes. |
| 6. Tempo | Existente. Calendário e relógio partilhado verificados em bancada. |
| 7. Flora contínua | Com problemas. Depósitos enviados a células descarregadas podem atingir o gravador antes de existir uma coorte residente. |
| 8. Geografia e saves | Existente. Identidades independentes, backup do estado da sessão e cena finita de referência. |
| 9. Agenda e desempenho | Experimental. Limite de início de tarefas, com excessos de orçamento e atraso de recuperação em saltos. |
| 10. Clima | Parcial. A grade e a continuidade são verificadas. A chuva pode abranger a maior parte das células e o balanço atmosférico usa unidades internas. |
| 11. Estações | Existente. Curvas sazonais e respostas por espécie foram testadas em bancada. |

O grafo operacional parte da geografia e do relógio e alimenta atmosfera → hidrologia → água disponível → população → representação. O clima também fornece temperatura, luz e vento diretamente à flora. O agendador controla a frequência e o WorldID isola a persistência. A atmosfera recebe umidade terrestre parametrizada. A cobertura ecológica ainda não fecha um balanço físico de evapotranspiração.

## Gate quantitativo

- Nenhum erro de execução na suíte e nenhum P0/P1 bloqueador confirmado em aberto.
- Estado reproduzível com a mesma seed, sequência lógica e modo de simulação.
- Conservação nas transferências explicitamente mensuradas, recursos finitos e não negativos, limites de caches respeitados.
- No perfil Leve, média de pelo menos 60 FPS e p99 de até 16,67 ms na travessia de referência. Meta preferencial de 90 FPS. RAM abaixo de 1 GiB.
- Orçamento ambiental experimental de 2 ms acompanhado por percentis, pico e atraso. Estado pendente deve convergir sob carga de exploração normal.
