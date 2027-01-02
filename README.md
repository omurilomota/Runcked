# FUGA

Jogo multiplayer de furtividade, perseguição e fuga, feito em **Godot 4.8** (GDScript, renderização GL Compatibility). Quatro fugitivos — cada um por si — tentam escapar de um mapa noturno enquanto um vigia neutro patrulha, investiga barulhos, persegue e prende quem encontra.

> v1.0.0 "Mochilas & Moedas" — jogável offline contra bots e online em salas privadas (servidor dedicado em VPS).

## Como jogar

- **Objetivo**: escapar do mapa. Quem completa a extração sai da partida; o jogo continua até o último fugitivo escapar ou o tempo acabar (8 min). Não há "primeiro vence" — cada um escapa quando consegue.
- **Cada um por si**: 4 fugitivos (cada um com sua cor) e 1 **vigia**, que é uma ameaça neutra — prende qualquer um que vir ou ouvir.
- **Seis mapas selecionáveis** (menu Jogar): **Escola Municipal** (padrão), **Mercado Municipal**, **Estação Linha Morta**, **Hospital São Camilo**, **Fazenda Santa Helena** e **Bairro Abandonado**.
- **Escola Municipal (46 × 30 m) — biblioteca, laboratório, banheiros, vestiário, pátio, quadra, refeitório, salas e coordenação**:
  - **A · Portão da Portaria** — **Chave do Portão**
  - **B · Portão da Quadra** — **Pé de Cabra**
  - **C · Janela do Refeitório** — **Alicate de Corte**
  - **D · Saída de Incêndio** — **Chave do Portão**
- **Mercado Municipal (52 × 34 m) — salão de vendas com gôndolas, câmara fria, açougue, estoque, doca de carga, escritório, adega, copa, banheiros, vestiário e estacionamento**:
  - **A · Portão da Doca** — **Alicate de Corte**
  - **B · Portão de Serviço** — **Pé de Cabra**
  - **C · Saída da Câmara Fria** — **Chave do Portão**
  - **D · Portão do Estacionamento** — **Chave do Portão**
- **Estação Linha Morta (56 × 30 m) — plataforma com trilhos e vagão parado, pátio de cargas, saguão com cancelas, bilheteria, banheiros, sala de controle, sala de espera e túnel**:
  - **A · Portão da Plataforma** — **Pé de Cabra**
  - **B · Saída das Cancelas** — **Chave do Portão**
  - **C · Cerca do Pátio de Cargas** — **Alicate de Corte**
  - **D · Boca do Túnel** — **Chave do Portão**
- **Hospital São Camilo (50 × 32 m, v0.9.0) — enfermaria, UTI, centro cirúrgico, corredor central, recepção, banheiros, farmácia, corredor sul, ambulatório, expurgo, vestiário, copa e estacionamento da ambulância**:
  - **A · Porta da Recepção** — **Cartão de Acesso** (leitora na porta; 2,5 s segurando E)
  - **B · Portão da Ambulância** — **Pé de Cabra**
  - **C · Janela da Farmácia** — **Alicate de Corte**
  - **D · Porta do Expurgo** — **Chave do Portão**
  - Macas servem de esconderijo (4 no total) e o quadro de energia fica no corredor central.
- **Fazenda Santa Helena (52 × 32 m, v0.9.0) — celeiro, galinheiro, curral, horta, pátio, sala, quarto, cozinha, silo, pasto e estufa**:
  - **A · Vala da Horta** — **Pá** (cava a vala; 5,5 s segurando E)
  - **B · Cerca Elétrica do Curral** — **só passa durante o blecaute** (desligue o quadro de energia da casa)
  - **C · Porteira do Pátio** — **Chave do Portão**
  - **D · Tela da Estufa** — **Alicate de Corte**
  - **Cão de guarda** no pátio: late quando um fugitivo passa correndo (ou andando sem agachar) perto dele, atraindo o vigia; **galinhas** no galinheiro cacarejam quando alguém se aproxima; fardos de feno, caixotes e sacos servem de esconderijo.
- **Bairro Abandonado**: Portão Principal (chave), Portão de Serviço (pé de cabra), Cerca do Pátio (alicate) e Bueiro da Viela Sul (pé de cabra).
- **Moedas e mochilas (v1.0.0)**: cada partida rende moedas (**+20** se você escapar, **+4** se não escapar) que ficam salvas no seu perfil (`user://profile.cfg`). No menu principal, a seção **Mochilas** vende cosméticos (Mochila Escolar grátis, Noturna 120, Pronto-Socorro 200, Tática 300, Neon 450); a mochila equipada tinge o seu marcador no placar e o seu lugar no ranking. As moedas são concedidas pelo cliente (também em partidas online).
- **Duração da partida (v1.0.0)**: no menu **Jogar**, escolha **6, 8 ou 10 minutos** para partidas offline; a escolha fica salva no perfil e vale também nos reinícios.
- **Quadro de energia**: as travas das rotas são elétricas. Segure E no **quadro de energia** do corredor por **3,5 s** para desligar a luz por **40 s** (blecaute): durante o blecaute o canal da rota roda em silêncio e a visão do vigia cai. Com a energia ligada, a trava resiste e o alarme toca.
- **Reivindicar (segurando E)**: com a ferramenta certa na mão, **segure E** perto da rota — Chave 4,5 s, Alicate 6,0 s, Pé de Cabra 7,0 s, Cartão de Acesso 2,5 s, Pá 5,5 s. O anel no centro da tela mostra o progresso ("DESTRAVANDO 62%") e o esforço gasta fôlego. Ao completar, a rota passa a ser **sua**: só você pode atravessá-la; para os demais vira barreira sólida ("REIVINDICADO POR…").
- **Janela de fuga**: a rota fica aberta por **32 s** e a extração exige **6 s** parado na zona de extração. Se a janela fechar, você reabre a própria rota segurando E sem gastar outro item (cooldown de 8 s). **Ser preso libera a rota** e leva seus itens para o armário do vigia.
- **Sabotagem**: um rival pode fechar a sua rota aberta segurando E por **1,2 s** perto dela ("SEGURE E — puxar alarme"). A rota sabotada volta a ficar trancada por 8 s antes de você reabrir.
- **O vigia**: se o alarme tocar (canal com a luz ligada), ele larga a ronda e vai ao portão em perseguição, fica em alerta por **12 s** (mais rápido e enxerga mais longe) e persegue em 3,6 m/s — correr ainda é a sua saída. Ele também investiga o barulho do quadro de energia e o barulho da garrafa quebrando.
- **Itens**: Pé de Cabra, Alicate de Corte, Chave do Portão, Cartão de Acesso (hospital), Pá (fazenda) e Garrafa (arremessável; quebra fazendo barulho e atrai o vigia). Há ferramentas suficientes para os quatro jogadores; os pontos de surgimento variam entre partidas e ficam em superfícies de verdade — mesas, balcões, arquibancada, prateleiras de armário, estantes e bancadas. **Ser preso confisca seus itens para o armário do vigia** (um slot por item); dá para recuperá-los segurando E no armário, no posto dele.
- **Barulho importa**: correr, abrir/forçar portas, garrafas e o alarme atraem o vigia. Agachar é quase silencioso e mais difícil de ver.
- **Esconderijos em primeira pessoa**: armários com frestas, caixotes, gôndola virada, quiosque, banca, vagão aberto e a mesa deitada de lado do refeitório (E para entrar/sair, dá para ficar embaixo dela) mostram o mundo pelas frestas, com visão reduzida e o chip **ESCONDIDO**. Se o vigia viu você entrar, ele vai até o esconderijo e te puxa.
- **Captura**: preso ao posto do vigia, o fugitivo é libertado automaticamente após 18 s, com penalidade (fica mais lento por um tempo) e os itens foram para o armário do vigia.
- **Distrações repetidas**: o vigia aprende a desconfiar de barulhos repetidos na mesma região.

### Primeiros passos

- Na primeira vez que abre o jogo, o menu oferece o **treino guiado de 2 min** (sem bots): mover, pegar a chave, desligar o quadro de energia, segurar E no Portão da Portaria, extrair e dicas de agachar/esconder/garrafa.
- O treino também fica em **Como jogar → Jogar treino**; a tela *Como jogar* resume a fuga em quatro passos (Ferramenta → Quadro de energia → Rota sua → Extração).
- Dicas contextuais aparecem uma única vez em partidas normais (pegar item, rota trancada, alarme, fôlego, esconderijo, garrafa).

### Controles

| Ação | Tecla |
| --- | --- |
| Mover / olhar | WASD / Mouse |
| Correr (gasta fôlego, faz barulho) | Shift |
| Pular (gasta fôlego; o pouso faz barulho) | Espaço |
| Agachar (silencioso) | C |
| Interagir / pegar / esconder | E |
| Usar item selecionado | Clique esquerdo |
| Selecionar item | 1, 2, 3 |
| Trocar de item | Q ou roda do mouse |
| Descartar item | G |
| Pausa / liberar mouse | Esc |

No navegador, um clique na tela prende o mouse novamente durante a partida.

## Rodar o projeto

Requisitos: **Godot 4.8 stable** (executável `godot` no PATH).

```bash
# abrir no editor
godot --path .

# rodar direto (menu principal)
godot --path . --resolution 1280x720
```

### Testes headless

```bash
# regras, mapa, IA e partidas completas só com bots
godot --headless --path . --script res://tests/sim_autotest.gd

# linha do tempo de uma partida (seed e human=0/1)
godot --headless --path . --script res://tests/trace_match.gd -- 42

# multiplayer: sobe um servidor dedicado local e conecta 2 clientes
godot --headless --path . --script res://tests/net_autotest.gd

# áudio: valida biblioteca de sons, buses e mixagem
godot --headless --path . --script res://tests/audio_autotest.gd

# mapas (âncoras, rotas, waypoints) e portas (visual x colisão)
godot --headless --path . --script res://tests/map_autotest.gd
godot --headless --path . --script res://tests/doors_autotest.gd

# ritmo (30 partidas só com bots; mapa opcional) e onboarding (treino guiado)
godot --headless --path . --script res://tests/pacing_probe.gd -- 1 30 mercado
godot --headless --path . --script res://tests/pacing_probe.gd -- 1 30 estacao
godot --headless --path . --script res://tests/onboarding_autotest.gd
```

## Arquitetura

| Caminho | Papel |
| --- | --- |
| `scripts/core/map_def.gd`, `scripts/core/map_registry.gd`, `scripts/core/maps/` | Registro de mapas e dados de cada planta (escola, mercado, estação, hospital, fazenda, bairro): geometria, portas, esconderijos, itens, cão, galinhas, waypoints, rotas do vigia e zonas de extração |
| `scripts/core/match_sim.gd` | Simulação autoritativa da partida (regras, física, itens, portas, captura, extração, vitória) |
| `scripts/core/nav_graph.gd`, `nav_agent.gd`, `geom.gd` | Grafo de waypoints com A*, agente de navegação e utilidades de colisão/linha de visão |
| `scripts/ai/guard_ai.gd` | Vigia: patrulha, investigação, busca, perseguição, captura e aprendizado de distrações |
| `scripts/ai/bot_ai.gd` | Bots fugitivos: exploram pontos de interesse, usam itens, fogem do vigia e extraem |
| `scripts/net/offline_session.gd` | Sessão local: 1 humano + bots |
| `scripts/net/online_session.gd`, `net_client.gd` | Cliente online: WebSocket, autenticação por senha, snapshots, predição local e interpolação |
| `scripts/net/dedicated_server.gd` | Servidor dedicado headless: sala privada, autenticação, autoridade sobre a simulação |
| `scripts/ui/main.gd`, `game_view.gd`, `hud.gd`, `ui_theme.gd` | Menu, câmera em primeira pessoa/input/efeitos, HUD e tema visual (tudo em código) |
| `scripts/world/escola_builder.gd`, `mercado_builder.gd`, `estacao_builder.gd`, `hospital_builder.gd`, `fazenda_builder.gd`, `world_builder.gd`, `sfx.gd`, `sfx_player.gd` | Cenários 3D (cenas assadas por `tools/bake_*.gd`) e áudio sintetizado em código |
| `scripts/autoload/game_config.gd`, `settings.gd`, `profile.gd` | Parâmetros ajustáveis do jogo, configurações do jogador (`user://settings.cfg`) e perfil com moedas/mochilas/duração (`user://profile.cfg`) |
| `tests/` | Autotestes headless de simulação e de rede |
| `deploy/` | Arquivos de hospedagem em VPS (systemd, Caddy, env e script de inicialização) |
| `docs/hosting-vps.md` | Tutorial completo de hospedagem do servidor dedicado |

O cliente nunca simula o estado autoritativo em modo online: envia intenções (movimento, uso de itens), recebe snapshots e faz predição local apenas do próprio jogador.

## Multiplayer em VPS

O jogo inclui um servidor dedicado headless (WebSocket) com senha de sala e até 4 jogadores humanos; vagas vazias são completadas por bots, e quem cai durante a partida é substituído por um bot. Para amigos no navegador (HTTPS), o servidor deve ficar atrás de um proxy TLS (Caddy) para servir `wss://`.

O passo a passo completo está em [`docs/hosting-vps.md`](docs/hosting-vps.md) e também no próprio menu do jogo em **Como hospedar uma partida**.

## Builds e releases

Os presets de exportação (`export_presets.cfg`) geram:

| Preset | Comando | Saída |
| --- | --- | --- |
| `Web` | `godot --headless --path . --export-release "Web" build/web/index.html` | `build/web/` (sem threads, não exige COOP/COEP) |
| `Linux Server` | `godot --headless --path . --export-release "Linux Server" build/fuga-server-linux/fuga-server.x86_64` | binário dedicado com a feature `dedicated_server` |
| `Windows Desktop` | `godot --headless --path . --export-release "Windows Desktop" build/windows/fuga.exe` | executável para PC |

A release **v1.0.0** anexa o zip da build Web, o binário Linux do servidor e o executável Windows.

## Gitflow e Gitmoji

- Branches: `main` (estável, com tags de release), `develop` (integração), `feature/*`, `fix/*`, `chore/*`, `docs/*`, `release/*`.
- Features entram em `develop` por merge `--no-ff`; `develop` entra em `main` por `release/*` com merge `--no-ff`.
- Mensagens de commit seguem [gitmoji](https://gitmoji.dev/) no formato `<emoji> <tipo>(<escopo>): <descrição>` (ex.: `✨ feat(ui): ...`, `🐛 fix(net): ...`, `📝 docs: ...`).

## Design e assets

- Identidade visual **Perímetro Noturno** (tokens em `scripts/ui/design.gd`): paleta azul-noite/âmbar, tipografia Chakra Petch, keycaps, chips e scanlines; HUD, menus, viewmodel em primeira pessoa e personagens procedurais próprios.
- Ambiente 3.0: fachadas detalhadas por prédio (kit em `scripts/world/facade_kit.gd`), props com MultiMesh, texturas PBR CC0 do ambientCG, céu estrelado e iluminação noturna.
- Escola Municipal (v0.5.0): cena Godot real (`scenes/escola.tscn`, gerada por `tools/bake_escola.gd`), com teto, luminárias, carteiras, quadra, refeitório e iluminação interna; o bairro usa o construtor procedural antigo (`scripts/world/world_builder.gd`).
- Mercado Municipal e Estação Linha Morta (v0.8.0): cenas Godot assadas (`scenes/mercado.tscn`, `scenes/estacao.tscn`, geradas por `tools/bake_mercado.gd` e `tools/bake_estacao.gd`) com gôndolas, câmara fria, doca, trilhos, vagão parado, cancelas e túnel; os construtores herdam a maquinaria de lotes/materiais do EscolaBuilder.
- Fuga Suada (v0.6.0): âncoras de ferramentas ficam a 12 m ou mais da rota que abrem e em outro cômodo; HUD com anel de canal, prompts "SEGURE E —", chip ALERTA, avisos de sabotagem e claim perdido.
- Hospital São Camilo e Fazenda Santa Helena (v0.9.0): cenas Godot assadas (`scenes/hospital.tscn`, `scenes/fazenda.tscn`, geradas por `tools/bake_hospital.gd` e `tools/bake_fazenda.gd`), com macas de esconderijo, leitora de cartão, cerca elétrica, cão de guarda, galinhas, horta, celeiro, silo, pasto e estufa.
- Áudio 3.0: efeitos gravados CC0 (Kenney, OpenGameArt, Freesound) em `assets/audio/sfx/`, mixagem em buses com limiter/reverb e síntese apenas como fallback. Créditos em `CREDITS.md`.

- Cenário, personagens, animações, UI, ícones e efeitos sonoros foram criados em código no próprio projeto (procedurais). Poucos assets externos (fonte OFL e faixas de áudio CC0) estão listados em [`CREDITS.md`](CREDITS.md), mantendo o design original.

## Licença

MIT — veja [`LICENSE`](LICENSE).
