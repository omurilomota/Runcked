extends RefCounted
## Parâmetros ajustáveis do jogo.
## Este script é usado por preload (não depende de autoload), então funciona
## igualmente no cliente, no servidor headless e nos testes de simulação.

# --- Partida ---
const MATCH_TIME := 480.0 # 8 minutos
const PLAYER_COUNT := 4
const EXTRACT_TIME := 6.0 # tempo dentro da zona de extração para escapar
const GATE_WINDOW := 32.0 # janela de extração de uma rota reivindicada (calibrada na v0.6.0: 22 -> 32)
const GATE_REOPEN_CD := 8.0 # espera para o dono reabrir a própria rota
const SABOTAGE_TIME := 1.2 # tempo segurando E para fechar a rota aberta de um rival
const DETAIN_TIME := 18.0 # libertação automática após este tempo (v0.7.0: 25 -> 18, partida segue após o primeiro)
const CAPTURE_RANGE := 1.5
const DETAIN_SLOW_TIME := 12.0
const DETAIN_SLOW_FACTOR := 0.65
const ROUND_END_DELAY := 8.0 # tempo até o servidor aceitar nova partida

# --- Jogador ---
const PLAYER_HEIGHT := 1.8
const PLAYER_CROUCH_HEIGHT := 1.1
const PLAYER_RADIUS := 0.35
const WALK_SPEED := 3.2
const RUN_SPEED := 4.8
const CROUCH_SPEED := 1.9
const STAMINA_MAX := 1.0
const STAMINA_DRAIN := 0.2 # 5 s correndo com stamina cheia
const STAMINA_REGEN := 0.12
const STAMINA_RUN_MIN := 0.08
const EYE_HEIGHT := 1.6
const CROUCH_EYE_HEIGHT := 1.05
const INTERACT_RANGE := 2.2
const INVENTORY_SIZE := 3
const MAX_BOTTLES := 2

# --- Pulo (altura visual; a colisão continua 2D no plano XZ) ---
const JUMP_SPEED := 5.2 # velocidade vertical inicial (m/s)
const JUMP_GRAVITY := 15.0 # m/s²
const JUMP_STAMINA_COST := 0.15 # fôlego consumido por pulo
const JUMP_GROUND_Y := 0.0

# --- Ferramentas ---
const TOOL_HOLD_KEY := 4.5 # segundos segurando E para destrancar com a chave (v0.7.0: canal longo)
const TOOL_HOLD_CUTTER := 6.0 # segundos segurando E para cortar a cerca
const TOOL_HOLD_CROWBAR := 7.0 # segundos segurando E para arrombar a rota
const TOOL_HOLD_CARD := 2.5 # segundos segurando E para passar o cartão na leitora (v0.9.0)
const TOOL_HOLD_SHOVEL := 5.5 # segundos segurando E para cavar a vala (v0.9.0)
const CHANNEL_RANGE := 2.4 # distância máxima da porta durante o canal
const CHANNEL_STAMINA_DRAIN := 0.18 # fôlego por segundo durante o canal
const CHANNEL_NOISE_INTERVAL := 0.45 # intervalo do pulso de ruído do canal
const CHANNEL_NOISE_RADIUS := 6.0 # raio do pulso de ruído "tool_work"
const CHANNEL_ALARM_INTERVAL := 1.2 # com energia ligada o canal resiste e pulsa alarme neste intervalo
const SABOTAGE_RANGE := 2.4 # distância máxima para sabotar uma rota rival
const CROWBAR_RANGE := 2.0
const CROWBAR_ARC_DEG := 75.0
const STUN_TIME_CROWBAR_GUARD := 3.0
const STUN_TIME_CROWBAR_PLAYER := 2.0
const STUN_TIME_BOTTLE_GUARD := 1.2
const STUN_TIME_BOTTLE_PLAYER := 1.0
const STUN_IMMUNITY_PLAYER := 6.0
const STUN_IMMUNITY_GUARD := 8.0
const BOTTLE_THROW_SPEED := 12.0
const BOTTLE_UP_SPEED := 2.4
const BOTTLE_GRAVITY := 9.8
const BOTTLE_MAX_TIME := 1.6
const BOTTLE_HIT_RADIUS := 0.9

# --- Quadro de energia, blecaute e armário do vigia (v0.7.0) ---
const BREAKER_HOLD_TIME := 3.5 # segundos segurando E no quadro de energia
const BREAKER_RANGE := 1.9 # distância máxima do quadro durante o canal
const BREAKER_NOISE_RADIUS := 14.0 # ruído "breaker" ao desligar a energia
const BLACKOUT_TIME := 40.0 # duração do blecaute
const GUARD_VIEW_BLACKOUT_MULT := 0.6 # alcance de visão do vigia durante o blecaute
const CABINET_HOLD_TIME := 1.0 # segundos segurando E para retirar um item do armário
const CABINET_RANGE := 1.9 # distância máxima do armário para retirar itens

# --- Ruído (raio em metros) ---
const NOISE_STEP_WALK := 2.5
const NOISE_STEP_RUN := 7.0
const NOISE_STEP_CROUCH := 0.8
const NOISE_STEP_GUARD := 9.0
const NOISE_DOOR_OPEN := 6.0
const NOISE_DOOR_CLOSE := 4.0
const NOISE_DOOR_FORCE := 14.0
const NOISE_ALARM := 50.0
const NOISE_BOTTLE_BREAK := 22.0
const NOISE_SWING := 8.0
const NOISE_CAPTURE := 16.0
const NOISE_LANDING := 4.5
const NOISE_DOG_BARK := 22.0 # latido do cão de guarda (v0.9.0)
const NOISE_CHICKEN := 7.0 # galinhas assustadas no galinheiro (v0.9.0)
const STEP_INTERVAL_WALK := 0.45
const STEP_INTERVAL_RUN := 0.3
const STEP_INTERVAL_CROUCH := 0.7

# --- Vigia ---
const GUARD_RADIUS := 0.45
const GUARD_WALK_SPEED := 2.4
const GUARD_INVESTIGATE_SPEED := 3.0
const GUARD_SEARCH_SPEED := 3.2
const GUARD_CHASE_SPEED := 3.6 # calibrada na v0.7.0: um pouco abaixo do correr dos bots (3,8) para dar fuga
const GUARD_VIEW_RANGE := 16.0
const GUARD_VIEW_RANGE_RUN := 20.0
const GUARD_VIEW_RANGE_CROUCH_FACTOR := 0.55
const GUARD_FOV_DEG := 100.0
const GUARD_CHASE_FOV_DEG := 140.0
const GUARD_EYE_HEIGHT := 1.7
const GUARD_LOSE_SIGHT_TIME := 1.0
const GUARD_CAPTURE_TIME := 0.7
const GUARD_INVESTIGATE_TIMEOUT := 16.0
const GUARD_SEARCH_TIME := 3.5
const GUARD_PATROL_PAUSE := 1.0
const GUARD_TURN_SPEED := 2.4 # rad/s
const GUARD_DECOY_LEARN_COUNT := 2
const GUARD_DECOY_IGNORE_TIME := 25.0
const GUARD_DECOY_REGION_RADIUS := 9.0
const GUARD_LOS_PAUSE_INVESTIGATE := 1.5
const DOG_SENSE_RADIUS := 6.0 # distância em que o cão percebe um fugitivo de pé/correndo (v0.9.0)
const DOG_BARK_COOLDOWN := 7.0 # intervalo mínimo entre latidos
const CHICKEN_RADIUS := 1.9 # distância em que passar perto espanta as galinhas
const CHICKEN_COOLDOWN := 4.0 # intervalo mínimo entre sustos das galinhas
const GUARD_ALARM_SEARCH := 5.0 # busca no local do alarme de rota antes de voltar (v0.6.0: 8 -> 5)
const GUARD_ALARM_FOCUS_RANGE := 5.0 # a caminho do alarme, só persegue quem cruza a esta distância
const ALERT_TIME := 12.0 # vigia em alerta após um alarme de rota (v0.6.0: 20 -> 12)
const ALERT_PATROL_MULT := 1.08 # patrulha/retorno/investigação mais rápidos em alerta (v0.6.0: 1,15 -> 1,08)
const ALERT_VIEW_MULT := 1.12 # alcance de visão maior em alerta (v0.6.0: 1,2 -> 1,12)

# --- Bots fugitivos ---
const BOT_SPEED := 2.6
const BOT_RUN_SPEED := 3.8
const BOT_VIEW_RANGE := 18.0 # bots eretos precisam notar o vigia antes do alcance dele (16m)
const BOT_FOV_DEG := 160.0
const BOT_ITEM_VIEW_RANGE := 6.0
const BOT_GUARD_SAFE_DIST := 8.0
const BOT_GUARD_EVADE_DIST := 8.0
const BOT_THINK_INTERVAL := 0.65
const BOT_EVADE_TIME := 2.6
const BOT_HEAR_GUARD := 9.0
const BOT_USE_HIDEOUT_DIST := 6.0
const BOT_ITEM_RESERVATION_MARGIN := 2.0
const BOT_POI_SEARCH_TIME := 3.0
const BOT_THINK_JITTER := 0.35 # intervalo de reação: 0.65–1.0 s
const BOT_POI_PAUSE_MIN := 0.5 # pausa ao explorar um ponto de interesse
const BOT_POI_PAUSE_MAX := 1.6
const BOT_HESITATE_MIN := 0.8 # hesitação ocasional (vigia perto / rota perdida)
const BOT_HESITATE_MAX := 2.5
const BOT_HESITATE_CHANCE := 0.35
const BOT_HESITATE_DIST := 14.0
const BOT_HESITATE_COOLDOWN := 8.0
const BOT_CLAIM_HESITATE_CHANCE := 0.55
const BOT_STAGE_DIST := 12.0 # distância do portão onde espera quando o vigia ronda a zona
const BOT_SAFE_WORK_DIST := 8.0 # bot só para no quadro/armário/rota se o vigia conhecido estiver mais longe
const BOT_CHANNEL_SAFE_DIST := 16.0 # bot só encosta na rota (canal com alarme) se o vigia conhecido estiver longe
const BOT_CROUCH_GUARD_DIST := 16.0 # agacha só com o vigia conhecido e mais perto que isto
const BOT_CANCEL_DIST := 5.0 # cancela o canal/retirada em andamento só com o vigia muito perto

# --- Rede ---
const NET_TICK_RATE := 30.0
const NET_SNAPSHOT_RATE := 15.0
const NET_MAX_PLAYERS := 4
const NET_AUTH_TIMEOUT := 12.0
const NET_MAX_AUTH_ATTEMPTS := 5
const NET_DEFAULT_PORT := 9000
const NET_LOBBY_READY_TIMEOUT := 30.0

# --- Mapa ---
const MAP_NAME := "Bairro Abandonado"
const MAP_HALF_X := 32.0
const MAP_HALF_Z := 28.0

const ITEM_NAMES := {
	"crowbar": "Pé de cabra",
	"bottle": "Garrafa",
	"key": "Chave do Portão",
	"cutter": "Alicate de Corte",
	"card": "Cartão de Acesso",
	"shovel": "Pá",
}

## Tipos de ferramenta (rotas de fuga) e de itens sorteáveis (v0.9.0).
const TOOL_TYPES := ["key", "crowbar", "cutter", "shovel", "card"]
const ITEM_TYPES := ["key", "crowbar", "cutter", "shovel", "card", "bottle"]

const PLAYER_COLORS := [
	Color(0.42, 0.66, 0.72),
	Color(0.72, 0.42, 0.44),
	Color(0.62, 0.68, 0.40),
	Color(0.82, 0.68, 0.38),
]
