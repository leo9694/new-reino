# Procedural World Engine

- Preserve funcionalidades existentes e mantenha a cena finita utilizável como referência. Registre cada marco em Git.
- Use Godot 4.7.2 Standard, GDScript tipado, Compatibility e execução offline. Gere geometria, cores e texturas em código. Imagens em `docs/screenshots/` são evidência e ficam fora da importação Godot.
- Hardware de referência de 10 núcleos e 12 threads, Intel Core i5-1235U, Intel UHD integrada, 16 GB e SSD NVMe no Windows 11. Compare perfis a 1280 × 720 antes de alterar padrões. Meça p95, p99, geração e RAM. As metas são 30 FPS estáveis, 60 FPS desejáveis e menos de 1 GB no perfil mais leve.
- Separe matemática, geração de dados, renderização e árvore de cena. Limite filas e caches e publique recursos e nós na thread principal.
- Use chaves inteiras de chunk, coordenadas globais para altura e clima e substreams de coordenada e categoria para objetos locais. A origem visual pode mudar sem alterar o mundo lógico.
- Versione mudanças incompatíveis em `core/seeds/world_seed.gd`. Preserve a v1 para a cena finita. Use a versão de paisagem para mudanças na forma do relevo. Use a versão de vegetação para mudanças de composição e aparência que preservam geografia e rochas. Perfis e LOD mudam somente a representação e a distância.
- Use nomes descritivos, snake_case, tipos explícitos para valores variantes e blocos curtos.
- Execute `Testar.ps1` antes da entrega e `Medir.ps1` para mudanças de desempenho. Registre build, hardware, resolução, perfil, trajeto e condições da medição.
- Consulte `docs/TESTING.md` para os roteiros de regressão, persistência, longo prazo e relatórios. Use `docs/WORLD_STABILITY_REPORT.md` para registrar a aprovação da fundação antes de expandir a simulação.

## Referência Painterly Fantasy

- Use a [referência visual](docs/reference/painterly-fantasy.png) para orientar paleta, luz, contraste, silhuetas e planos atmosféricos. Mantenha o arquivo de referência fora da importação Godot e gere a arte do mundo em código.
- Preserve o comparador em **F1 → Pintura** para conferir os dois acabamentos na mesma câmera. Compare-os com sombras funcionais no Compatibility e registre antes e depois para cada marco visual.
- Trate a fantasia estilizada painterly como direção principal. Priorize cor, forma, material e composição e expresse essas escolhas em regras procedurais.
- Use a floresta baixa e o deserto como referência de qualidade para biomas futuros. Avalie o ganho visual e o custo de cada recurso gráfico na Intel UHD de referência.

## Ecologia procedural

- Preserve a independência entre ecologia e renderização. Use coordenadas ecológicas globais de 32 m, dias lógicos inteiros e eventos derivados de seed, célula, espécie e dia.
- Use a hidrologia como fonte ambiental. A água normalizada do solo é uma disponibilidade ecológica e não um segundo volume de rios ou lagos.
- Mantenha os experimentos de flora isolados e execute os testes headless de longo prazo antes de alterar a vegetação usada pelo streaming.

- Preserve o identificador ecológico ao revisar o DNA visual. Versione de forma independente as receitas de anatomia e de tecido em `world_seed.gd`.
- Exiba o custo de malhas e texturas botânicas no laboratório. Gere imagens CPU em segundo plano e faça o upload na thread principal. Mantenha o limite de cache verificável.

- Preserve a receita regional de cada WorldID e o caminho clássico dos saves anteriores. Valide novos biomas pela cena jogável com `Testar.ps1 -Regional`, além da auditoria do atlas. Registre capturas dentro do jogo na documentação.
- Preserve os SpeciesIDs legados e registre novas espécies pela faixa de IDs desacoplada do habitat. Mantenha o índice ambiental, os mapas potenciais e a população persistida como fontes distintas. Use apenas catálogos sintéticos para ensaios acima da capacidade do mundo atual.
- Preserve a massa das remessas durante a compactação e registre o excedente do banco como matéria morta. Valide integrações com os perfis de regressão e documente os fluxos de fronteira antes de ampliar biomas.

## Geografia e agenda ambiental

- O mundo principal deve começar em 64 × 64 km. Preserve a cena de referência e os saves antigos em seus caminhos originais. Identifique cada partida por WorldID e versionamento do manifesto.
- Resolva contorno, nível do mar e portais de drenagem em coordenadas globais. Gere imagens de mapa sem instanciar chunks. Limite exploração e streaming aos retângulos suportados.
- Reutilize o relógio global e a fila ambiental. Meça orçamento, atrasos, picos e retenção a 1280 × 720. Registre excessos de orçamento, inclusive ao adiantar dias.

## Clima e estações

- Use o instante lógico existente e uma grade atmosférica compacta. Preserve a conservação do transporte entre células e teste a integração com diferentes orçamentos.
- Versione o estado climático dentro da sessão do WorldID. Mantenha a classificação geográfica e os identificadores das espécies independentes do clima dinâmico.
- Compare chuva, vento e neblina na mesma câmera. Mantenha ensaios climáticos isolados e peça confirmação para saltos no tempo do mundo.

## Solo e recursos biológicos

- Preserve um estoque por recurso. O solo mantém água por camada em mm e NPK em g/m². A hidrologia mantém o volume dos corpos d’água. Trate intercâmbios ainda aproximados como fronteiras explícitas de balanço.
- Aloque tecidos dentro da biomassa da coorte. Use o banco existente para sementes e mantenha os experimentos de consumo isolados.
- Valide conservação, migração dos registros da flora e consulta regional antes de ampliar a simulação. Use `Testar.ps1 -Prolongado` e `Medir.ps1 -Perfil Leve -Ceu -Solo`.
