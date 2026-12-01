# Direção artística

A floresta usa verdes frios nas sombras e verdes amarelados no sol, copas arredondadas em volumes sobrepostos e clareiras que alternam campos e bosques. No deserto, areia dourada, cactos verde-acinzentados e pedras quentes acompanham dunas alongadas. Entre os dois, as cores, o relevo e a vegetação seguem o peso climático.

A aparência pintada vem das cores de vértice, do contraste entre faces, do grão procedural discreto e da perspectiva atmosférica. Todos os objetos de cena são gerados em tempo real a partir de primitivas construídas em código. A direção seguiu a descrição e as paletas do anexo textual disponível.

Capturas produzidas pelo renderizador Compatibility no perfil Leve a 1280 × 720.

- [Floresta baixa](screenshots/floresta.png)
- [Deserto](screenshots/deserto.png)
- [Transição](screenshots/transicao.png)


O refinamento das formas, materiais e composições de vegetação está documentado com novas capturas. [Vegetação](VEGETACAO.md)


## Paisagem v4

A floresta baixa recebe verdes mais frios nas encostas sombreadas, prados quentes e terra castanha nas áreas expostas. No deserto, luz de areia dourada, recortes de argila e pedra avermelhada distinguem cristas e áreas secas. A aridez introduz gradualmente solo seco, reduz a presença de árvores e aumenta a de plantas secas. O peso climático contínuo mistura os pigmentos de base em toda a faixa de transição.

O terreno mantém a grade de 33 × 33 por chunk. A floresta usa baixios suaves e contrafortes. No deserto, cristas assimétricas seguem um eixo de vento alongado, com escarpas reservadas à combinação de altitude e crista. As amostras de altura e cor continuam em coordenadas globais. A composição usa bosques e clareiras já determinísticos e dá maior presença a rochas expostas. Ao localizar uma região em **F1 → Dados**, o motor pontua 16 rumos por abertura do primeiro plano, enquadramento lateral e recuperação do horizonte.

A paleta central reúne solo, rocha, madeira, folhagem e cactos. As manchas em duas escalas, a inclinação e a incidência aproximada das encostas entram na cor por vértice. O solo mantém um único grão procedural de 64 × 64, compartilhado e repetido sem emenda. O céu, a única luz direcional e a névoa de profundidade são nativos do Compatibility.

Em **F1 → Arte**, ajuste saturação, contraste, temperatura solar, névoa, variação do terreno, força da paleta e visibilidade da transição. A visibilidade regula a secagem cromática intermediária. A interpolação entre biomas permanece contínua. Ajustes de névoa e temperatura são imediatos ao aplicar. Os controles de pigmento repintam os chunks mantendo a posição e a seed. O seletor de perfil é o mesmo da aba Gráficos.

[Floresta v4](screenshots/arte_floresta.png) · [Deserto v4](screenshots/arte_deserto.png) · [Transição v4](screenshots/arte_transicao.png) · [Benchmark da paisagem](ART_PERFORMANCE.md)


A revisão de sombras acrescenta projeção solar de curto alcance e contato no chão. [Sistema de sombras](SOMBRAS.md)
