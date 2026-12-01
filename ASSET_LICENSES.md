# Registro de Licenças de Assets — DEAD BREATH

| Campo | Valor |
|---|---|
| Criado | 2026-11-20 (F1-014) |
| Responsável | Art & Environment; conferido pelo Technical Reviewer em toda revisão |

## Regras

1. **Nenhum asset externo entra no repositório sem uma linha nesta tabela**: modelo, textura, material, som, música, fonte, HDRI ou animação.
2. A decisão **D-06** foi aprovada pelo usuário em 2026-11-20. Assets **CC0** entram sem aprovação extra (fontes preferidas: Poly Haven, ambientCG, Quaternius, Kenney). Qualquer outra licença (CC-BY, royalty-free etc.) exige aprovação do Project Director e do usuário, registrada na coluna "Aprovado por".
3. Assets criados no projeto não precisam de linha; o histórico do git é a origem.
4. Guarde a URL da página do asset (não do download direto) e a data em que a licença foi conferida.
5. Baixe somente da página oficial da fonte. Só arquivos de dados (texturas, modelos, sons, HDRIs); nada executável.
6. Assets externos ficam em `game/content/<tipo>/external/<fonte>/` para que a origem seja óbvia no caminho.

## Assets externos

| Asset (caminho no repo) | Fonte | Autor | Licença | URL | Conferido em | Aprovado por |
|---|---|---|---|---|---|---|
| `game/content/textures/external/ambientcg/WoodFloor041/` (mapas 1K JPG: color, normal GL, roughness, AO); material `game/content/materials/mat_floor_wood.tres` | ambientCG (https://ambientcg.com) | ambientCG (a página não informa autor individual) | CC0 (declarada na página: "All assets are released under the Creative Commons CC0 license") | https://ambientcg.com/a/WoodFloor041 | 2026-11-20 | D-06 |
| `game/content/textures/external/ambientcg/Carpet016/` (mapas 1K JPG: color, normal GL, roughness, AO); material `game/content/materials/mat_floor_carpet.tres` | ambientCG (https://ambientcg.com) | ambientCG (a página não informa autor individual) | CC0 (declarada na página) | https://ambientcg.com/a/Carpet016 | 2026-11-20 | D-06 |
| `game/content/textures/external/ambientcg/Tiles142/` (mapas 1K JPG: color, normal GL, roughness); material `game/content/materials/mat_floor_tile.tres` | ambientCG (https://ambientcg.com) | ambientCG (a página não informa autor individual) | CC0 (declarada na página) | https://ambientcg.com/a/Tiles142 | 2026-11-20 | D-06 |
| `game/content/textures/external/ambientcg/Concrete036/` (mapas 1K JPG: color, normal GL, roughness); material `game/content/materials/mat_floor_concrete.tres` | ambientCG (https://ambientcg.com) | ambientCG (a página não informa autor individual) | CC0 (declarada na página) | https://ambientcg.com/a/Concrete036 | 2026-11-20 | D-06 |
| `game/content/textures/external/ambientcg/Plaster007/` (mapas 1K JPG: color, normal GL, roughness, AO); material `game/content/materials/mat_wall_plaster.tres` | ambientCG (https://ambientcg.com) | ambientCG (a página não informa autor individual) | CC0 (declarada na página) | https://ambientcg.com/a/Plaster007 | 2026-11-20 | D-06 |

Assets externos atuais: cinco materiais CC0 do ambientCG (F1-D03), 1K JPG, só os mapas usados. Os arquivos ZIP baixados não foram versionados, e os arquivos de exportação incluídos nos ZIPs (.blend, .usdc, .mtlx) não foram copiados.

**F5-006:** nenhum asset externo novo. Os cinco materiais acima seguem em uso no térreo do capítulo 1; a arte da F5-006 foi feita com materiais procedurais e tinta de albedo nos existentes (ver abaixo). Nenhum download foi feito nesta etapa.

### SHA-256 dos mapas em uso (arquivos extraídos, conferidos em 2026-12-01)

Limitação: o SHA-256 do ZIP original de cada asset não foi registrado na F1-D03 e não pode ser recuperado agora. O valor abaixo é o do arquivo JPG que está no repositório (o que de fato entra no jogo). Para a próxima importação, registrar também o SHA-256 do ZIP.

| Arquivo | SHA-256 |
|---|---|
| `WoodFloor041_1K-JPG_Color.jpg` | 36eab3c16a56ecdd3bae9a5b187434843d05c545ac52af7f0ea4f7ff81096b84 |
| `WoodFloor041_1K-JPG_NormalGL.jpg` | 1fc3487f4fa2707b2882ff7cca134014f32f1c72548b6c1e5a9296b97f72836e |
| `WoodFloor041_1K-JPG_Roughness.jpg` | 1d7b339425e2d75e6ce98a781bee4a298ee8d8fa502c0c0f1c8274553c6bba9b |
| `WoodFloor041_1K-JPG_AmbientOcclusion.jpg` | 04fc5ef467e4711448f44f1812a74508d25dd814ed8c1defc5c8dd4070f353e3 |
| `Carpet016_1K-JPG_Color.jpg` | c6fca66d1d570d27a921d7cb35b1963e83844e2b8ceec70f0193db5e99e04123 |
| `Carpet016_1K-JPG_NormalGL.jpg` | 2820cad2593d1e1b58ce1fa38cb53e24be05bf935b40393c379be828a35755ea |
| `Carpet016_1K-JPG_Roughness.jpg` | 307c7984100374da53261c51dee33665049e3fc5e0e90143da1f58b040298268 |
| `Carpet016_1K-JPG_AmbientOcclusion.jpg` | 8c87e08fa0edfb5d466166bbdc981110cf32dae3486b16a074fe0230ec907ba6 |
| `Tiles142_1K-JPG_Color.jpg` | 08e2689460d2e1c81f3d1d208da41d033a9c60c18a16e219f65b8f1b6745dc7a |
| `Tiles142_1K-JPG_NormalGL.jpg` | fbc596bbf3fdaead22c8ca7ab0d57071ace433a6c8a5d4fd29b6e6229df7707e |
| `Tiles142_1K-JPG_Roughness.jpg` | 5b494bffff0074523bdc6020113d962dbf6a359afc96ee5dfd71a90f452e4ffa |
| `Concrete036_1K-JPG_Color.jpg` | 8b618898cadda99188f3d667e4a09c2108f07bbc800cc1c0a4f300653b221adb |
| `Concrete036_1K-JPG_NormalGL.jpg` | c5c8bd16dd7db40b45f4d71e4fec6a9f77f6dfb2424dc00319f5fddb40c898f0 |
| `Concrete036_1K-JPG_Roughness.jpg` | 32c2de96e9a0804fe093587fa157a700f5d59c5f457a911f93cf49030e146699 |
| `Plaster007_1K-JPG_Color.jpg` | bef928e219791fc7b5df99b9896b526375f999bb6358b9a008f1e4b2abce844f |
| `Plaster007_1K-JPG_NormalGL.jpg` | dad06a54a13b75de7876cc24dd48eb85d34b98565f2819feb8be4cc9438ecf78 |
| `Plaster007_1K-JPG_Roughness.jpg` | 7bc92fc916b9b0876595acf5f7db582f50508b62a70cac3d659d1833178be218 |
| `Plaster007_1K-JPG_AmbientOcclusion.jpg` | 25e7a8f1bf929fd356a38bc5c8540b5bde17c4dd9db4c9b0d2d66e98d60ca55c |

### Materiais procedurais (sem asset externo, sem licença a registrar)

Criados no projeto (regra 3). Só albedo, rugosidade e emissão; nenhuma textura.

| Material (`game/content/materials/`) | Uso |
|---|---|
| `mat_furniture_wood.tres` | móveis greybox (cama, guarda-roupa, estante, aparador, criado-mudo) |
| `mat_appliance_enamel.tres` | geladeira, pia, máquina de lavar |
| `mat_counter_stone.tres` | bancada da cozinha |
| `mat_plastic_dark.tres` | secretária eletrônica, costuras de portas |
| `mat_bedding_cloth.tres` | colchão e manta |
| `mat_paper_photo.tres` | foto na geladeira (CLUE-C1-02), travesseiro |
| `mat_book_muted.tres`, `mat_book_slate.tres` | livros da estante |
| `mat_chrome_worn.tres` | puxadores, torneira, fita da secretária |
| `mat_lamp_shade.tres`, `mat_lamp_bulb.tres` | luminárias de teto (a lâmpada é emissiva) |

Tinta de albedo nos materiais CC0 existentes (F5-006, ART_DIRECTION §2): `mat_floor_tile.tres` (0,80; 0,79; 0,76) e `mat_floor_carpet.tres` (0,86; 0,83; 0,79).
