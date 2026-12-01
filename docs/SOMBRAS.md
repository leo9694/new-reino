# Sombras do mundo contínuo

A luz direcional existente projeta sombras perto do explorador. Uma segunda camada multiplica suavemente a cor do terreno sob árvores, cactos, arbustos e rochas médias ou grandes. As duas camadas têm controles independentes em **F1 → Sombras**.

## Perfis a 720p

| Perfil | Sol dinâmico por padrão | Distância solar | Mapa direcional | Faixa do contato |
| --- | --- | ---: | --- | ---: |
| Ultra Leve | Desligado | 22 m quando ligado manualmente | 512², ortogonal quando ligado | 54 m |
| Leve | Ligado | 34 m | 1.024², ortogonal | 72 m |
| Equilibrado | Ligado | 68 m | 2.048², duas divisões | 106 m |

O atlas direcional usa 16 bits e é desativado quando a sombra dinâmica está desligada. Terreno, copas, cactos e rochas próximos projetam sombras. Arbustos verdes também podem projetar sombra na qualidade Equilibrado. O mapa usa desvanecimento de distância e filtragem leve. O sol permanece a única luz direcional. No Compatibility, a contribuição direcional com sombra passa por uma composição aditiva em sRGB. A energia desse caminho foi calibrada na Intel UHD para preservar a leitura da paleta ao comparar os modos. [DirectionalLight3D](https://docs.godotengine.org/en/4.7/classes/class_directionallight3d.html) · [Shader do Compatibility](https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/drivers/gles3/shaders/scene.glsl)

## Projeção de contato

Cada mancha elíptica reutiliza a triangulação da grade do terreno. O gerador usa a mesma diagonal dos chunks e o anel externo de amostras para acompanhar encostas e atravessar bordas. Um deslocamento vertical de 4,5 cm evita conflito de profundidade. O shader aplica queda radial e desaparece com a distância. Um lote de malha por chunk compartilha o material e usa o mesmo corte por densidade dos MultiMeshes. Os índices, as máscaras e a projeção são preparados no orçamento de geração do chunk. As duas camadas preservam a seed, a distribuição, as alturas e as colisões do mundo.

O painel altera intensidade, suavidade, distância solar e qualidade do atlas. **Comparar sem sombras** suspende as duas camadas temporariamente. Ao desmarcar, as escolhas anteriores são restauradas. **Aplicar ajustes de sombra** confirma os valores numéricos. Os perfis gráficos continuam na aba **Gráficos**.

[Comparação no bosque sem sombra](screenshots/sombras_bosque_sem.png) · [Somente contato](screenshots/sombras_bosque_contato.png) · [Sombra híbrida](screenshots/sombras_bosque_hibrida.png) · [Deserto](screenshots/sombras_deserto.png) · [Medições](SHADOW_PERFORMANCE.md)
