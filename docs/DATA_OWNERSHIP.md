# Propriedade dos dados

| Dado | Proprietário | Consumidores e fronteiras |
| --- | --- | --- |
| WorldID e receita | Manifesto de WorldStore | Geografia, clima, hidrologia, streaming e catálogo recebem a seed e a versão regional. |
| Perfis estáticos dos biomas | Atlas regional da receita | Relevo, clima, ecótonos, vegetação, laboratório e mapas consultam a mesma grade. |
| Coordenadas globais | Campo geográfico e chaves inteiras | A âncora gráfica converte a câmera sem alterar as chaves. |
| Minuto e calendário | WorldTime | Clima, água, flora e luz. Os demais instantes indicam progresso local. |
| Temperatura, precipitação e umidade atmosférica | ClimateGrid | Solo, água, flora e arte consultam a grade. Perfis estáticos orientam bioma e tipo de solo. |
| Água superficial e gelo de lago | Região hidrográfica | Projeção consulta vazão, volume e gelo. Ecologia consulta inundação e pode retirar água para recarga capilar. |
| Água, neve, N/P/K e matéria morta do solo | SoilBucket por célula | Hidratação, fertilidade e matéria orgânica normalizada são leituras derivadas. |
| População, biomassa e tecidos | Coortes de Population | Recursos retiram da coorte; arte e laboratório leem projeções. |
| Sementes | Banco da coorte ou remessa persistente | Germinação consome o banco. Dispersão transfere quantidade e proporção hereditária. |
| Identidades e linhagens | Catálogo de flora do mundo | Representantes, texturas e variantes referenciam a definição. |

Atmosfera usa unidades internas. Solo usa mm, e bacias usam m³. A integração volumétrica depende de uma fronteira comum para precipitação, recarga e escoamento.
