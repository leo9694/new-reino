# Procedural World Engine

- Preserve as funcionalidades existentes e mantenha o projeto executável ao concluir cada marco.
- Use Godot 4 Standard, GDScript tipado, Compatibility e operações offline. Gere malhas, cores e demais recursos visuais por código ou shaders nativos. Recursos artísticos importados, modelos de ML e serviços externos ficam fora do motor.
- Hardware de referência de 10 núcleos e 12 threads, Intel Core i5-1235U, Intel UHD integrada, 16 GB de RAM e SSD NVMe em Windows 11.
- Use 1280×720 como referência. Meça tempo de frame, geração e memória no hardware alvo antes de alterar padrões. As metas são 30 FPS estáveis, 60 FPS desejáveis e menos de 1 GB de RAM no cenário inicial.
- Separe funções matemáticas e dados de malha de nós, iluminação e materiais. Reutilize recursos em memória. Evite abstrações para marcos futuros.
- Use coordenadas globais para amostrar o mundo. Derive fluxos por seed, categoria e coordenadas. Mudanças incompatíveis na geração exigem revisão da versão em `world_seed.gd`. Fixe a versão da Godot para comparar resultados.
- Use nomes descritivos, snake_case, tipos explícitos para valores variantes e blocos curtos. Registre mudanças por funcionalidade em Git.
- Execute `Testar.ps1` antes de entregar mudanças e use `Medir.ps1` para alterações de desempenho. Registre versão da engine, configuração e condições da medição.
