# Créditos — FUGA

## Assets externos

| Asset | Arquivo(s) | Autor | Fonte | Licença |
| --- | --- | --- | --- | --- |
| Chakra Petch (fonte) | `assets/fonts/ChakraPetch-Regular.ttf`, `ChakraPetch-SemiBold.ttf`, `ChakraPetch-Bold.ttf` | The Chakra Petch Project Authors (Cadson Demak) | https://github.com/google/fonts/tree/main/ofl/chakrapetch | SIL Open Font License 1.1 — texto completo em `assets/fonts/OFL.txt` |
| Scifi City – Ambient Loop (ambiente urbano) | `assets/audio/amb_city.ogg` | TinyWorlds | https://opengameart.org/content/scifi-city-ambient-loop | CC0 1.0 Universal (Domínio Público) |
| Crickets Ambient Noise – loopable (grilos) | `assets/audio/amb_crickets.mp3` | Wolfgang_ (atribuição opcional: Ted Kerr) | https://opengameart.org/content/crickets-ambient-noise-loopable | CC0 1.0 Universal (Domínio Público) |
| Suspense (loop de tensão) | `assets/audio/tense_suspense.ogg` | wipics | https://opengameart.org/content/suspense-0 | CC0 1.0 Universal (Domínio Público) |
| Asphalt033 (asfalto PBR) | `assets/textures/asphalt/asphalt_color.jpg`, `asphalt_normal.jpg`, `asphalt_roughness.jpg` | ambientCG (Lennart Demes) | https://ambientcg.com/a/Asphalt033 | CC0 1.0 Universal |
| Bricks075A (tijolo PBR) | `assets/textures/brick/brick_color.jpg`, `brick_normal.jpg`, `brick_roughness.jpg` | ambientCG (Lennart Demes) | https://ambientcg.com/a/Bricks075A | CC0 1.0 Universal |
| Concrete034 (concreto PBR) | `assets/textures/concrete/concrete_color.jpg`, `concrete_normal.jpg`, `concrete_roughness.jpg` | ambientCG (Lennart Demes) | https://ambientcg.com/a/Concrete034 | CC0 1.0 Universal |
| CorrugatedSteel007A (chapa ondulada PBR) | `assets/textures/corrugated/corrugated_color.jpg`, `corrugated_normal.jpg`, `corrugated_roughness.jpg` | ambientCG (Lennart Demes) | https://ambientcg.com/a/CorrugatedSteel007A | CC0 1.0 Universal |
| Ground037 (terra PBR) | `assets/textures/ground/ground_color.jpg`, `ground_normal.jpg`, `ground_roughness.jpg` | ambientCG (Lennart Demes) | https://ambientcg.com/a/Ground037 | CC0 1.0 Universal |
| Metal032 (metal PBR) | `assets/textures/metal/metal_color.jpg`, `metal_normal.jpg`, `metal_roughness.jpg` | ambientCG (Lennart Demes) | https://ambientcg.com/a/Metal032 | CC0 1.0 Universal |
| Wood066 (madeira PBR) | `assets/textures/wood/wood_color.jpg`, `wood_normal.jpg`, `wood_roughness.jpg` | ambientCG (Lennart Demes) | https://ambientcg.com/a/Wood066 | CC0 1.0 Universal |

As licenças CC0 1.0 foram verificadas nas páginas de origem de cada arquivo no OpenGameArt em 28/12/2026. A licença SIL OFL 1.1 da fonte segue junto do arquivo em `assets/fonts/OFL.txt`.

As texturas PBR do ambientCG foram baixadas em 29/12/2026 (pacotes `1K-JPG`, mapas Color, NormalGL e Roughness) e são distribuídas sob CC0 1.0 Universal (https://docs.ambientcg.com/license/).

## Assets originais do projeto (sem dependências externas)

- **Shaders procedurais** (`scripts/world/shaders/`): asfalto, tijolo, concreto, madeira, metal, terra e piso interno (materiais legados/madeira das portas), além dos shaders novos `sky_night.gdshader` (céu estrelado), `light_cone.gdshader` (cones de luz dos postes) e `ground_pool.gdshader` (poças de luz no chão); criados para o FUGA.
- **Kits de cenário** (`scripts/world/facade_kit.gd`, `scripts/world/props_kit.gd`, `scripts/world/world_batch.gd`): fachadas detalhadas, props de rua e lotes MultiMesh.
- **Sons sintetizados** (`scripts/world/sfx.gd`): efeitos e loops procedurais de ambiente e tensão, gerados em tempo de execução.
- **Ícones SVG** (`assets/icons/crowbar.svg`, `bottle.svg`, `key.svg`, `logo.svg`): desenhados para o FUGA.
