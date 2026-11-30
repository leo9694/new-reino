# Algoritmos

| Algoritmo | Parâmetros e finalidade | Custo esperado |
| --- | --- | --- |
| Derivação de seed | Mistura estável de 32 bits sobre versão, duas metades da seed, bytes UTF-8 da categoria e coordenadas inteiras. Cada fluxo RNG recebe a própria seed. | Linear no comprimento da categoria |
| Smoothstep e normalização | `inverse_lerp` com saturação em 0–1. A curva cúbica suaviza transições de relevo e cor. | Constante por chamada |
| Simplex suavizado com fBm | Camada de colinas com frequência e oitavas ajustáveis. Ganho 0,46 e lacunaridade 2. | Linear no número de oitavas por amostra |
| Vales | Segunda camada com seed própria, duas oitavas e 38% da frequência das colinas. A máscara suave modula altura média e amplitude das colinas. | Duas oitavas por amostra de altura |
| Perlin para variação cromática | Duas oitavas e frequência 2,3 vezes a das colinas. O resultado normalizado varia as cores do chão. | Duas oitavas por vértice |
| Heightmap indexado | Grade de 129 × 129 vértices espaçados em 2 m, com dois triângulos por célula e winding horário. As diferenças centrais calculam as normais com o mesmo passo. | Tempo e espaço quadráticos no número de células por lado |
| Colisão por grade | Mesmas alturas e diagonal da malha. A escala uniforme de 2 converte a unidade nativa em 2 m, com alturas pré-divididas pelo mesmo fator. | Preparação linear no número de vértices |
| Máscaras de cor | Interpola prado e crista por altura relativa, e terra e pedra conforme a inclinação. | Constante por vértice |

A UI aceita seeds inteiras assinadas de 32 bits. O núcleo mistura seeds assinadas de 64 bits e usa a derivação de 32 bits nas instâncias FastNoiseLite. Reproduza um terreno usando os mesmos parâmetros, algoritmo v1 e build oficial da engine. O uso de ponto flutuante e das implementações nativas limita a garantia de igualdade binária entre arquiteturas ou versões diferentes.

A fábrica aceita os tipos de ruído e fractais de FastNoiseLite. Os marcos A e B exercitam Simplex, Perlin e fBm. Regras de distribuição de flora, Poisson disk, ruído celular, ridged e domain warp podem ser avaliados com a vegetação e com o refinamento ambiental. [FastNoiseLite](https://docs.godotengine.org/en/4.7/classes/class_fastnoiselite.html)
