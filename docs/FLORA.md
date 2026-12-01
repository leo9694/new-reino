# Procedural Flora Engine

Primeira entrega dos marcos A e B. Na seed atual, abra **F1 → Flora** para consultar o catálogo por bioma, família e raridade. O laboratório amostra uma área de 3 × 3 células perto do jogador. **Rodar** ativa o relógio do experimento. Os botões avançam um dia, um mês de 30 dias ou um ano de 365 dias. Selecione seca ou chuva intensa para ver o efeito sobre o solo, a população e a biomassa. Restaurar cria uma nova amostra local. **Ir até a espécie selecionada** move o explorador para o centro da célula mais próxima onde exista uma população simulada da espécie. Quando a espécie está ausente na amostra, a busca verifica outros habitats usando a seed, o relevo, o clima e a hidrologia. A busca prioriza células com população inicial prevista e, na falta delas, visita um habitat adequado para exibir um exemplar de inspeção. A câmera enquadra o exemplar do genoma selecionado, com contorno vermelho. O exemplar é temporário, separado dos lotes de vegetação e do estado ecológico persistente. [Contorno no mundo](screenshots/flora_contorno.png)

## Modelo

- O catálogo gera 100 espécies por bioma. As quantidades por tipo funcional são configuráveis no construtor. As cotas padrão de raridade são 40 comuns, 30 incomuns, 20 raras, 8 épicas e 2 lendárias por bioma. Identidade, genoma e eventos usam a versão `FLORA_VERSION`.
- A formação inicial sorteia populações maduras, jovens e envelhecidas onde há suporte. Raridade estreita as faixas ambientais e reduz a extensão regional do habitat inicial. A reprodução posterior depende da adequação e dos recursos locais.
- As células de 32 m amostram altitude, inclinação, temperatura, aridez e umidade no mundo existente. A hidrologia fornece profundidade nominal e influência de margem no centro da célula. Água, fertilidade, nutrientes, matéria orgânica, sombra e espaço são índices de 0 a 1. A água do solo chega a um máximo definido pela retenção. O experimento não retira vazão nem volume da simulação hídrica.
- A adequação combina água, luz, temperatura, solo, altitude, inclinação, aridez e espaço. Espécies aquáticas exigem água rasa. Espécies terrestres exigem solo fora da área inundada. Algumas atravessam a transição entre biomas conforme sua tolerância.
- O módulo de ciclo individual cobre semente, germinação, jovem, adulta, envelhecida, morta e decomposição. A simulação populacional guarda coortes de sementes, jovens, adultos e velhos. As quantidades fracionárias representam indivíduos esperados. A biomassa usa unidades relativas. O laboratório mostra o resultado agregado.
- Biomassa reduz espaço, luz e recursos disponíveis. Mortalidade adiciona matéria orgânica. Em clareiras, pioneiras aproveitam o espaço aberto e espécies que dependem de solo estruturado melhoram as chances com o acúmulo de matéria orgânica.
- Dispersão usa eventos determinísticos por célula, espécie e instante lógico. Vento, água, queda, propagação rasteira e vegetativa diferem na fração que se espalha para células adjacentes. A direção é sorteada, inclusive no caso da água. A ligação entre a direção da dispersão aquática e o fluxo do rio fica para a integração regional.

## Verificação

```powershell
. ./tools/Godot.ps1
& $GodotConsole --headless --path . --script res://tests/test_flora.gd
./Testar.ps1 -Grafico
./Medir.ps1 -Perfil Leve
```

A suíte final passou em 59,19 s, com 12,52 s no teste da flora e zero falhas. O teste gráfico abriu a aba, confirmou as 200 espécies e avançou o relógio um dia. O simulador testa cinco seeds em nove cenários por 1, 10 e 100 anos. O roteiro usa passos de 7 dias até o primeiro ano e 30 dias nos horizontes seguintes. A ordem inversa de inserção de células também foi testada. Valores médios por quadrícula de teste ao fim de 100 anos.

| Cenário | Indivíduos esperados | Espécies presentes | Biomassa |
| --- | ---: | ---: | ---: |
| Normal | 23,7 | 4,4 | 26,61 |
| Seca | 27,5 | 1,4 | 17,21 |
| Excesso de água | 29,0 | 4,0 | 21,06 |
| Solo pobre | 0,0 | 0,0 | 0,00 |
| Competição | 35,4 | 2,8 | 27,37 |
| Clareira | 20,8 | 3,8 | 26,59 |
| Margem de rio | 27,3 | 4,0 | 21,05 |
| Deserto isolado | 8,4 | 2,2 | 8,52 |
| Deserto com rio | 5,4 | 3,0 | 6,85 |

A seca favoreceu algumas espécies resistentes, com menor diversidade e biomassa apesar do número maior de indivíduos. O cenário de solo pobre extinguiu as populações locais. A suíte preserva esses resultados como casos de calibração. A amostra da hidrologia real usa a região do lago da seed 28491. Os testes de 100 anos usam perfis ambientais controlados para isolar as causas.

## Limites desta entrega

O experimento dura enquanto a cena está aberta. Ao restaurar a amostra ou mudar a configuração do mundo, ele reinicia. O fluxo ecológico ainda não altera instâncias visíveis e não roda em regiões descarregadas. Persistência do mundo, conversões de LOD ecológico, geometria por genoma e estágio, mapas botânicos e ligação bidirecional com a hidrologia pertencem aos marcos seguintes.

## Benchmark gráfico

Godot 4.7.2 Standard, Compatibility, Intel UHD OpenGL 3.3, perfil Leve a 1280 × 720, seed 28491, raio dois e sombras ativas. A base em Git é `59ed261`. O benchmark mede a exploração padrão, com a aba Flora fechada. Ele mede o custo da integração da interface em repouso.

| Vista | FPS antes → depois | p99 antes → depois (ms) |
| --- | ---: | ---: |
| Floresta | 118,24 → 120,22 | 14,96 → 9,39 |
| Deserto | 119,06 → 116,44 | 12,58 → 16,92 |
| Transição | 119,68 → 120,21 | 10,27 → 9,41 |
| Travessia de 128 m | 119,35 → 118,95 | 11,33 → 13,10 |

A travessia manteve colisão nas 76 amostras. O tempo médio de quadro na travessia passou de 8,38 para 8,41 ms. O pico residente passou de 384,4 para 386,7 MiB. A geração média dos 60 chunks, incluindo a espera de publicação, passou de 77,67 para 56,14 ms em uma única medição por versão. Esses números não medem uma futura população ativa em todo o mundo. O experimento limita novas etapas diárias a uma janela de processamento de 1.200 µs por frame. Uma etapa já iniciada conclui antes da troca de frame.
