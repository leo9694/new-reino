# Balanços de recursos

## Fronteiras e unidades

| Estoque e unidade | Entradas | Saídas e transformações |
| --- | --- | --- |
| Água no solo, mm | Precipitação e entrada capilar modelada | Evaporação, transpiração, drenagem e excesso. O estado superficial fica na hidrologia. |
| Água em lagos, m³ | Vazão de entrada integrada no passo | Evaporação, infiltração e transbordamento. Transferências locais ligam lagos da mesma região. |
| N/P/K, g/m² | Reserva mineral inicial, solos e compartimentos de origem | Absorção pelo crescimento, reciclagem e retirada por coleta. Intemperismo transfere da rocha. |
| Biomassa, kg secos/m² | Crescimento condicionado por água, NPK, luz e habitat | Tecidos descartados, mortalidade, sementes e colheita. A energia e o carbono de crescimento são entradas do modelo. |
| Sementes esperadas | Produção debitada da biomassa e trânsito entre células | Germinação, inviabilidade, excedente local e coleta. Uma unidade corresponde a 0,004 kg secos/m² no modelo. |
| Matéria morta, kg secos/m² | Mortalidade, tecidos descartados e sementes inviáveis | Decomposição transfere NPK e perde carbono. Colheita exporta o que retirou. |

Os testes medem estoque inicial + entradas − saídas − estoque final. Para as três células conectadas, a tolerância de água é 0,002 mm por reservatório acumulado e a de NPK é 0,04 g/m² na distância do vetor agregado. As tolerâncias absorvem arredondamento de vetores de precisão simples e milhares de passos.

## Defeitos corrigidos

- Remessas eram limitadas a seis sementes por espécie e data, antes de chegar ao solo. As coalescências truncavam novamente o saldo. O diário mantém a massa em trânsito e compacta datas em ordem cronológica. O banco local aceita até sua capacidade; o excesso vai para matéria morta. Entregas atrasadas continuam sujeitas ao passo de agregação.
- A retirada de matéria orgânica usava um denominador mínimo de 0,00001. Em um estoque de 0,000002 kg/m², a primeira chamada retirava o valor completo e deixava saldo para uma segunda retirada. O saldo agora é calculado com o estoque efetivo.
- O limite de NPK profundo considerava toda a reserva quando faltava mineral na superfície. A absorção profunda usa a parcela alcançável pelas raízes. O teste inclui uma superfície sem NPK.
- Registros de flora incompatíveis ou ilegíveis agora preservam o arquivo e impedem a regeneração automática da célula naquela janela. A gravação periódica segue para outras células enquanto um registro estiver bloqueado.

## Limite entre solo, bacias e clima

Os balanços locais são verificáveis. Na receita regional, a água retirada de um lago para recarga capilar é subtraída do volume da bacia e registrada como entrada no solo. O gelo reduz a transferência. A precipitação já alimenta a vazão de bacia pela forçante regional, e a drenagem atual do solo carece de um operador volumétrico comum para entrar nessa vazão. A recarga profunda e o retorno atmosférico mantêm balanços locais. [Propriedade](DATA_OWNERSHIP.md)

O estoque local de neve usa milímetros de água equivalente e separa acúmulo, degelo e exportação sólida. O excedente acima de 1.200 mm sai pelo termo de exportação. O balanço da célula conserva a entrada sólida como estoque mais degelo mais exportação. A redistribuição entre células congeladas é uma fronteira em aberto.
