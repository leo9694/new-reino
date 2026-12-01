# Procedural World Engine

- Preserve funcionalidades existentes e mantenha a cena finita utilizável como referência. Registre cada marco em Git.
- Use Godot 4.7.2 Standard, GDScript tipado, Compatibility e execução offline. Gere geometria, cores e texturas em código. Imagens em `docs/screenshots/` são evidência e ficam fora da importação Godot.
- Hardware de referência de 10 núcleos e 12 threads, Intel Core i5-1235U, Intel UHD integrada, 16 GB e SSD NVMe no Windows 11. Compare perfis a 1280 × 720 antes de alterar padrões. Meça p95, p99, geração e RAM. As metas são 30 FPS estáveis, 60 FPS desejáveis e menos de 1 GB no perfil mais leve.
- Separe matemática, geração de dados, renderização e árvore de cena. Limite filas e caches e publique recursos e nós na thread principal.
- Use chaves inteiras de chunk, coordenadas globais para altura e clima e substreams de coordenada e categoria para objetos locais. A origem visual pode mudar sem alterar o mundo lógico.
- Versione mudanças incompatíveis em `core/seeds/world_seed.gd`. Preserve a v1 para a cena finita. Use a versão de paisagem para mudanças na forma do relevo. Use a versão de vegetação para mudanças de composição e aparência que preservam geografia e rochas. Perfis e LOD mudam somente a representação e a distância.
- Use nomes descritivos, snake_case, tipos explícitos para valores variantes e blocos curtos.
- Execute `Testar.ps1` antes da entrega e `Medir.ps1` para mudanças de desempenho. Registre build, hardware, resolução, perfil, trajeto e condições da medição.
