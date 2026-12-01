class_name EnemyController
extends CharacterBody3D
## EnemyController (L2, COMPONENT_CONTRACTS §8.1, SYSTEM_ARCHITECTURE §6; F4-004): corpo do inimigo (THE OBSERVER na F4).
## Grupo "enemy". Tick de IA com process_physics_priority = -40:
##   1. avalia cada nó do grupo "perceivable" pelo VisionSensor (só entra no lote o que tem visibilidade > 0);
##   2. drena o HearingSensor (os sons já foram entregues pelo AcousticWorld em -60);
##   3. monta o PerceptBatch (squad vazio: D4-02) com os resultados de inspeções pendentes (ENM-INV-2);
##   4. chama EnemyBrain.tick com o EnemyWorldQuery;
##   5. aplica o EnemyIntent: destino e velocidade (NavigationAgent3D), olhar (corpo e olho), passagem por porta (D4-03),
##      fala pelo NoiseEmitter filho (uma vez por transição) e passos.
## Captura: o EnemyCaptureArea (-30) repassa por player_caught; o controlador emite EventBus.player_captured. Nada da
## captura entra no lote (ENM-INV-1).
##
## Firewall (ARC-01, FW-INV-1): este arquivo não referencia o jogador. O único dado vindo do mundo sobre o jogador é o
## que o VisionSensor e o HearingSensor entregam.
##
## Decisões (F4-004):
## - Sensores: o perfil é copiado para o VisionSensor (alcance, FOV) e o HearingSensor (limiar, margem) em _ready.
## - Fonte dos sons do inimigo: "enemy_<enemy_id>". O owner_id do HearingSensor é a mesma fonte (o próprio som não volta).
## - Rota: marcadores do grupo "patrol_point" com metadado route_id igual ao deste inimigo, na ordem do metadado order,
##   dentro do mesmo ramo do pai (o nível).
## - Navegação: o tick só roda com o mapa pronto: com região registrada, MAP_MIN_ITERATION sincronismos e
##   MAP_SETTLE_FRAMES frames forçados. Antes disso map_get_path falha em pontos da malha (medido: sem isso, o primeiro
##   tick caía em SEARCH sem investigar). Sem o mapa pronto em MAP_WAIT_LIMIT_FRAMES, segue com um Log.error.
##   O destino do agente é projetado na malha (map_get_closest_point):
##   uma pista de som pode vir na altura da fonte (ex.: respiração a 1,6 m). Só é reposto quando muda mais de
##   TARGET_EPSILON_M.
## - Olhar: o corpo gira no plano (yaw) para o alvo, sem limite de velocidade de giro (greybox; limitação do relatório).
##   O olho inclina até PITCH_MAX_DEG para cima ou para baixo.
## - Portas (D4-03): o agente avisa com link_reached ao chegar a um NavLink_<door_id>. Porta fechada: Door.interact com
##   este inimigo como ator (ruído de 50 dB sai da própria porta). O agente espera a porta abrir. Se a porta relata
##   bloqueio (o painel encosta no inimigo, camadas 2, 3 e 4), o inimigo recua RETREAT_M para fora do arco e espera de
##   novo: a porta nunca empurra nem prende o inimigo. Porta trancada não é rota (EnemyDoorLinkGate).
## - Travamento (D4-11, validação F4-011 v2): subida de degrau (STEP_HEIGHT_M), desvio e desistência do destino
##   (STUCK_TIMEOUT_S) e suspensão de link de porta que só volta com a porta destravada (LINK_SUSPEND_S). Ver as
##   constantes.
## - Passos (PHY-12 e legendas): a cada STRIDE_*_M percorrido no chão, FOOTSTEP (andar) ou RUNNING (perseguição), com o
##   modificador de superfície de NoiseLevels. A marcha vem da velocidade do intent e do perfil.
## - reset_to: cérebro novo, semente do RNG de volta ao valor inicial, posição de spawn, captura rearmada. Estado
##   inicial que não é PATROL vira PATROL com Log.warn (só a patrulha existe na F4).
## - Inspeção (AI-08, ENM-INV-2): o esconderijo é um nó do grupo "hideable" com metadado persist_id e um método
##   inspect(by_enemy_id) -> bool (contrato da F5). Achou: um VisualPercept na posição do esconderijo, entregue no tick
##   seguinte. Não achou: nada. Na F4 não há esconderijos, então esta via não é exercitada no jogo.
## Autor: AI Engineer (F4-004).

const GROUP: StringName = &"enemy"
const PROCESS_PRIORITY: int = -40
const LOG_CATEGORY: StringName = &"enemy"
const SOURCE_PREFIX: String = "enemy_"
const PATROL_GROUP: StringName = &"patrol_point"
const HIDEABLE_GROUP: StringName = &"hideable"
const ROUTE_META: StringName = &"route_id"
const ORDER_META: StringName = &"order"
const PERSIST_META: StringName = &"persist_id"
const DOOR_LINK_META: StringName = &"door_id"
const NOISE_LEVELS: NoiseLevels = preload("res://content/data/acoustics/noise_levels.tres")
const WORLD_STATIC_MASK: int = 1
const SURFACE_META: StringName = &"surface"
const DEFAULT_SURFACE: StringName = &"concrete"
const RUN_GAIT: StringName = &"run"
const WALK_GAIT: StringName = &"walk"
const SLOW_GAIT: StringName = &"slow"
const STRIDE_SLOW_M: float = 0.6
const STRIDE_WALK_M: float = 0.7
const STRIDE_RUN_M: float = 1.1
const SPEED_EPSILON: float = 0.001
const LOOK_EPSILON_M: float = 0.001
## BUG-019 (QA F4-011): com 30°, o olho mirava o chão da rota e o cone efetivo encolhia de 55° para cerca de 48,5°.
const PITCH_MAX_DEG: float = 10.0
## BUG-017 (QA F4-011): a passagem por porta desiste depois deste tempo (painel travado por um objeto no arco) e o link
## daquela porta fica desligado por LINK_SUSPEND_S, para a navegação procurar outro caminho; depois é religado.
const PASSAGE_TIMEOUT_S: float = 6.0
const LINK_SUSPEND_S: float = 12.0
## BUG-017 reaberto (QA F4-011 v2): o link religado a cada 12 s levava o Observer de volta ao arco travado. Agora o
## link só volta com a porta destravada (painel parado ou livre). Se a porta não está travada (o bloqueio era outro),
## cada nova suspensão do mesmo link dobra o tempo, até LINK_SUSPEND_MAX_S; a contagem esquece depois de
## LINK_STRIKE_MEMORY_S com o link ligado.
const LINK_SUSPEND_MAX_S: float = 120.0
const LINK_STRIKE_MEMORY_S: float = 60.0
## BUG-017, segundo caso, e BUG-023 (QA F4-011 v2): tentando andar e sem sair do lugar (menos de STUCK_MOVE_M) por
## STUCK_TIMEOUT_S, o inimigo está preso. A recuperação, em ordem:
##   1. porta travada (painel parado no meio do arco) com link a até STUCK_LINK_RADIUS_M: suspende esse link;
##   2. até MAX_DETOURS desvios para o lado (DETOUR_SIDE_M, recuando DETOUR_BACK_M), escolhidos por test_move;
##   3. desiste: suspende o link de porta próximo ou, sem porta, marca o destino como bloqueado por BLOCKED_TARGET_S
##      (EnemyWorldQuery.mark_blocked: o cérebro troca de destino pelas regras de inalcançável) e recua.
## A malha não conhece objetos dinâmicos (um objeto arremessado no caminho): sem isso, o inimigo ficava parado.
const STUCK_TIMEOUT_S: float = 2.0
const STUCK_MOVE_M: float = 0.3
const STUCK_LINK_RADIUS_M: float = 2.5
const MAX_DETOURS: int = 2
const DETOUR_SIDE_M: float = 1.0
const DETOUR_BACK_M: float = 0.3
const DETOUR_TIMEOUT_S: float = 2.5
## Um novo travamento a mais que isto do anterior é outro obstáculo: a contagem de desvios recomeça.
const DETOUR_RESET_M: float = 2.0
## test_move do desvio sai 5 cm acima do piso, para o contato com o chão não contar como obstáculo.
const DETOUR_PROBE_LIFT_M: float = 0.05
const BLOCKED_TARGET_S: float = 20.0
## BUG-024 (QA F4-011 v2): a malha é assada com agent_max_climb de 0,3 m (sandbox_navmesh.tres) e passa pela escada,
## mas a cápsula (raio 0,3 m) trata a quina de um degrau de 0,18 m como parede (normal a ~66° da vertical) e parava no
## degrau. O corpo sobe o que a malha considera caminhável: degrau de até STEP_HEIGHT_M, só em geometria estática
## (camada 1; objeto dinâmico não vira degrau). Teste com test_move: sobe, avança STEP_PROBE_M (o centro da cápsula
## passa a menos de 0,21 m da quina, onde o contato já é chão) e desce até um piso.
const STEP_HEIGHT_M: float = 0.3
const STEP_PROBE_M: float = 0.12
const STEP_MIN_RISE_M: float = 0.01
const STEP_DOWN_EXTRA_M: float = 0.05
const FLOOR_NORMAL_MIN_Y: float = 0.7071
const TARGET_EPSILON_M: float = 0.05
const MAP_WAIT_LIMIT_FRAMES: int = 120
const MAP_SETTLE_FRAMES: int = 2
## Sincronismos antes de o mapa responder a caminho: com a região já registrada, o primeiro sincronismo (iteration 1)
## ainda dá map_get_path vazio para pontos da malha (medido: o cérebro caía em SEARCH no primeiro tick).
const MAP_MIN_ITERATION: int = 2
const DOOR_RETREAT_M: float = 0.8
const DOOR_ARRIVE_M: float = 0.2
const RETREAT_SPEED_MS: float = 1.0
## Visibilidade de uma inspeção que achou o jogador (AI-08): inspeção de perto não deixa dúvida para a confirmação.
const INSPECTION_VISIBILITY: float = 1.0

enum DoorPassage { NONE, WAIT, RETREAT }

## Estado mudou (entre ticks). Para a apresentação e a telemetria.
signal state_changed(old_state: Enums.EnemyState, new_state: Enums.EnemyState)
## O inimigo capturou o jogador (CHASE e sobreposição). Repassado pelo EventBus.player_captured.
signal player_caught()

## Identificador do inimigo (grupo de falas e captura). Base da fonte de som: "enemy_<enemy_id>".
@export var enemy_id: StringName = &"observer"
## Perfil de IA (content/data/ai/*.tres). Sem perfil: AIProfile padrão e Log.error.
@export var profile: AIProfile
## Rota de patrulha: marcadores com este route_id.
@export var route_id: StringName = &"observer"
## Semente do RNG do inimigo (cérebro e amostragem de busca). Mesma semente, mesmo comportamento.
@export var brain_seed: int = 1

@onready var _eye: VisionSensor = $Eye
@onready var _hearing: HearingSensor = $HearingSensor
@onready var _noise: NoiseEmitter = $NoiseEmitter
@onready var _nav: NavigationAgent3D = $NavigationAgent3D
@onready var _capture: EnemyCaptureArea = $CaptureArea

var _brain: EnemyBrain = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _world_query: EnemyWorldQuery = null
var _route: PackedVector3Array = PackedVector3Array()
var _known_state: Enums.EnemyState = Enums.EnemyState.PATROL
var _pending_percepts: Array[VisualPercept] = []
var _last_batch: PerceptBatch = null
var _last_intent: EnemyIntent = null
var _nav_target: Vector3 = Vector3.ZERO
var _has_nav_target: bool = false
var _map_wait_frames: int = 0
var _map_settled_frames: int = 0
var _map_wait_reported: bool = false
var _gravity: float = 9.8
var _stride_m: float = 0.0
var _door_id: StringName = &""
var _door_entry: Vector3 = Vector3.ZERO
var _door_mid: Vector3 = Vector3.ZERO
var _retreat_point: Vector3 = Vector3.ZERO
var _has_retreat: bool = false
var _passage: DoorPassage = DoorPassage.NONE
var _passage_s: float = 0.0
var _door_link: NavigationLink3D = null
## Links suspensos por BUG-017: [link, instante mínimo de religar (s)].
var _suspended_links: Array = []
## Suspensões por link (instance id): [suspensões seguidas, instante em que foi religado (s)].
var _link_strikes: Dictionary = {}
var _stuck_s: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
## BUG-023: desvio em curso (ponto e tempo), desvios já tentados para o destino atual e onde foi o último travamento.
var _detour_active: bool = false
var _detour_point: Vector3 = Vector3.ZERO
var _detour_s: float = 0.0
var _detours: int = 0
var _detour_target: Vector3 = Vector3.ZERO
var _last_stuck_at: Vector3 = Vector3.ZERO
var _door_links: Array[NavigationLink3D] = []
var _door_links_ready: bool = false
var _doors: Dictionary = {}
var _source_id: StringName = &""
## F5-005b (determinismo da recarga, GAME-013/018): orientação e pitch de spawn, para reset_to voltar ao estado de carga.
var _spawn_basis: Basis = Basis.IDENTITY
var _eye_spawn_rotation: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(GROUP)
	process_physics_priority = PROCESS_PRIORITY
	if profile == null:
		Log.error(LOG_CATEGORY, "EnemyController '%s' sem AIProfile; usando o padrão" % [name])
		profile = AIProfile.new()
	_source_id = _make_source_id()
	_spawn_basis = global_transform.basis
	_eye_spawn_rotation = _eye.rotation
	_apply_profile()
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_nav.avoidance_enabled = false
	_nav.target_desired_distance = minf(_nav.target_desired_distance, EnemyBrain.ARRIVAL_RADIUS_M)
	_nav.link_reached.connect(_on_link_reached)
	_capture.player_caught.connect(_on_capture_area_caught)
	_route = _collect_route()
	if _route.is_empty():
		Log.error(LOG_CATEGORY, "EnemyController '%s': rota '%s' sem marcadores" % [name, route_id])
	_rng.seed = brain_seed
	_brain = EnemyBrain.new(profile, _rng)
	_world_query = EnemyWorldQuery.new(self, _nav.get_navigation_map(), _rng)
	_known_state = _brain.state


func _physics_process(delta: float) -> void:
	tick(delta)


## Um tick de IA: percepts, cérebro, intent. Chamado pelo tick de física (-40); os testes chamam direto.
func tick(delta: float) -> void:
	if not _navigation_ready():
		return
	var batch: PerceptBatch = _build_batch()
	var intent: EnemyIntent = _brain.tick(delta, batch, _world_query)
	_last_batch = batch
	_last_intent = intent
	if intent.inspect_hideable != &"":
		inspect_hideable(intent.inspect_hideable)
	if intent.voice_line != &"":
		_speak(intent.voice_line)
	_set_nav_target(intent.move_target)
	_look(intent.look_target)
	_drive(intent.move_speed, delta)
	_update_state_events()


## Estado atual do cérebro (lido pela captura e pela apresentação).
func get_state() -> Enums.EnemyState:
	return _brain.state


## Rota de patrulha em ordem (posições globais). Usada pelo EnemyWorldQuery.
func patrol_route() -> PackedVector3Array:
	return _route


## Estado do RNG do inimigo (cérebro e amostragem de busca) para o snapshot (F5-005a, D5-02). Inteiro de 64 bits.
func get_rng_state() -> int:
	return _rng.state


## Restaura o estado do RNG. Chamar depois de reset_to, que volta o RNG à semente (COMPONENT_CONTRACTS §12, passo 8).
func set_rng_state(state: int) -> void:
	_rng.state = state


## Último lote de percepts montado (teste e depuração). Vazio antes do primeiro tick.
func last_batch() -> PerceptBatch:
	return _last_batch


## Último intent aplicado (teste e depuração).
func last_intent() -> EnemyIntent:
	return _last_intent


## Volta ao estado inicial (CheckpointManager, F5). Cérebro novo; o RNG volta à semente de brain_seed.
func reset_to(initial: EnemyInitialState) -> void:
	if initial == null:
		Log.error(LOG_CATEGORY, "EnemyController.reset_to sem EnemyInitialState; nada feito")
		return
	if initial.state != Enums.EnemyState.PATROL:
		Log.warn(LOG_CATEGORY, "EnemyController '%s': estado inicial %d não existe na F4; usando PATROL" % [name, initial.state])
	_rng.seed = brain_seed
	_brain = EnemyBrain.new(profile, _rng)
	_world_query = EnemyWorldQuery.new(self, _nav.get_navigation_map(), _rng)
	# F5-005b (GAME-013/018): a recarga parte do mesmo estado que a primeira carga: orientação e olho de spawn, agente sem
	# caminho antigo, mapa sincronizado de novo (o assentamento dos primeiros quadros recomeça).
	global_transform = Transform3D(_spawn_basis, initial.spawn_position)
	_eye.rotation = _eye_spawn_rotation
	_nav.target_position = initial.spawn_position
	_map_settled_frames = 0
	velocity = Vector3.ZERO
	_pending_percepts.clear()
	# Revisão F4-010, R4-07: sons ouvidos antes do reset não chegam ao cérebro novo.
	_hearing.drain()
	_clear_passage()
	_restore_suspended_links()
	_end_detour()
	_detours = 0
	_stuck_s = 0.0
	_stuck_anchor = initial.spawn_position
	_has_nav_target = false
	_stride_m = 0.0
	_last_batch = null
	_last_intent = null
	_capture.rearm()
	_update_state_events()


## ENM-INV-2 (AI-08): converte o resultado de uma inspeção em percepts. Achou: exatamente um VisualPercept na posição
## do esconderijo. Não achou: nenhum. Função pura: não toca o cérebro nem o jogador.
static func percepts_from_inspection(found: bool, hideable_position: Vector3, time_s: float) -> Array[VisualPercept]:
	var out: Array[VisualPercept] = []
	if found:
		out.append(VisualPercept.create(INSPECTION_VISIBILITY, hideable_position, time_s))
	return out


## Marcha do passo pela velocidade comandada: correr (perseguição), andar (acima da patrulha) ou devagar.
func gait_for_speed(speed: float) -> StringName:
	if speed >= profile.chase_speed - SPEED_EPSILON:
		return RUN_GAIT
	if speed > profile.patrol_speed + SPEED_EPSILON:
		return WALK_GAIT
	return SLOW_GAIT


## Distância entre passos (m) para cada marcha.
static func stride_for_gait(gait: StringName) -> float:
	if gait == RUN_GAIT:
		return STRIDE_RUN_M
	if gait == WALK_GAIT:
		return STRIDE_WALK_M
	return STRIDE_SLOW_M


## Superfície (metadado "surface" do piso) reduzida às quatro do NoiseLevels. Desconhecida ou ausente: concreto.
static func normalise_surface(surface: StringName) -> StringName:
	if surface == &"wood" or surface == &"carpet" or surface == &"tile" or surface == &"concrete":
		return surface
	return DEFAULT_SURFACE


func _apply_profile() -> void:
	_eye.sight_range_m = profile.sight_range_m
	_eye.fov_deg = profile.fov_deg
	_hearing.hearing_threshold_db = profile.hearing_threshold_db
	_hearing.masking_margin_db = profile.masking_margin_db
	_hearing.owner_id = _source_id
	_noise.source_id = _source_id


func _make_source_id() -> StringName:
	var id_text: String = String(enemy_id)
	if id_text.is_empty():
		Log.error(LOG_CATEGORY, "EnemyController '%s' sem enemy_id; fonte 'enemy_unnamed'" % [name])
		id_text = "unnamed"
	return StringName(SOURCE_PREFIX + id_text)


## Espera o mapa de navegação sincronizar e assentar: o primeiro sincronismo (iteration > 0) ainda não responde a
## map_get_path para pontos fora do vértice inicial; MAP_SETTLE_FRAMES frames de física depois, responde (o mesmo
## cuidado do teste da sandbox, F4-008). Depois de MAP_WAIT_LIMIT_FRAMES sem sincronismo, segue com erro.
func _navigation_ready() -> bool:
	var map: RID = _nav.get_navigation_map()
	# Pronto = o mapa sincronizou e já tem região. Um sincronismo sem região (a NavigationRegion3D ainda não entrou no mapa)
	# dá map_get_closest_point = origem e map_get_path vazio: o cérebro cairia em SEARCH sem investigar.
	if NavigationServer3D.map_get_iteration_id(map) >= MAP_MIN_ITERATION and not NavigationServer3D.map_get_regions(map).is_empty():
		# Sincronização forçada enquanto assenta, uma vez por frame: o primeiro tick só consulta caminho com o mapa estável.
		_map_settled_frames += 1
		if _map_settled_frames <= MAP_SETTLE_FRAMES:
			NavigationServer3D.map_force_update(map)
			return false
		return true
	NavigationServer3D.map_force_update(map)
	_map_wait_frames += 1
	if _map_wait_frames < MAP_WAIT_LIMIT_FRAMES:
		return false
	if not _map_wait_reported:
		_map_wait_reported = true
		Log.error(LOG_CATEGORY, "EnemyController '%s': mapa de navegação sem sincronismo; seguindo sem navmesh" % [name])
	return true


## Percepts do tick (passos 1 a 3 do tick de IA).
func _build_batch() -> PerceptBatch:
	var batch: PerceptBatch = PerceptBatch.new()
	# Verificação F4-010, N1: só o VisionSensor conhece os alvos perceptíveis (FW-INV-1).
	batch.visual = _eye.evaluate_all(_scope())
	batch.heard = _hearing.drain()
	for percept: VisualPercept in _pending_percepts:
		batch.visual.append(percept)
	_pending_percepts.clear()
	return batch


## Alvo do agente: projetado na malha (uma pista de som pode vir na altura da fonte) e reposto só quando muda, para não
## refazer o caminho a cada tick.
func _set_nav_target(target: Vector3) -> void:
	var on_mesh: Vector3 = NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), target)
	if _has_nav_target and on_mesh.distance_to(_nav_target) <= TARGET_EPSILON_M:
		return
	_nav_target = on_mesh
	_has_nav_target = true
	_nav.target_position = on_mesh


## Olhar: o corpo gira no plano para o alvo, e o olho inclina até PITCH_MAX_DEG.
func _look(target: Vector3) -> void:
	var flat: Vector3 = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var flat_length: float = flat.length()
	if flat_length > LOOK_EPSILON_M:
		rotation.y = atan2(-flat.x, -flat.z)
	var rise: float = target.y - _eye.global_position.y
	var pitch: float = atan2(rise, flat_length)
	_eye.rotation.x = clampf(pitch, -deg_to_rad(PITCH_MAX_DEG), deg_to_rad(PITCH_MAX_DEG))


## Fonte de ruído deste inimigo (BUG-020): a Door a usa no ruído que este inimigo causa ao abri-la.
func noise_source_id() -> StringName:
	return _source_id


## Movimento: passagem por porta (espera ou recuo) ou o próximo ponto do caminho, então física do corpo e passos.
func _drive(speed: float, delta: float) -> void:
	_resume_suspended_links()
	_update_passage()
	if _passage != DoorPassage.NONE:
		_passage_s += delta
		if _passage_s >= PASSAGE_TIMEOUT_S:
			_give_up_passage()
	if _detour_active and (_passage != DoorPassage.NONE or speed <= SPEED_EPSILON):
		_end_detour()
	var horizontal: Vector3 = Vector3.ZERO
	if _passage == DoorPassage.RETREAT:
		horizontal = _toward(_retreat_point, RETREAT_SPEED_MS)
		if _flat_distance(global_position, _retreat_point) <= DOOR_ARRIVE_M:
			_passage = DoorPassage.WAIT
			horizontal = Vector3.ZERO
	elif _detour_active:
		horizontal = _detour_motion(speed, delta)
	elif _passage == DoorPassage.NONE and speed > SPEED_EPSILON and not _nav.is_navigation_finished():
		horizontal = _toward(_nav.get_next_path_position(), speed)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var grounded: bool = is_on_floor()
	if grounded:
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	# Só tenta subir depois de bater numa parede no tick anterior (a quina do degrau conta como parede): sem test_move
	# a cada tick em piso livre.
	if grounded and is_on_wall() and horizontal.length() > SPEED_EPSILON and _try_step_up(horizontal * delta):
		velocity.y = 0.0
	var before: Vector3 = global_position
	move_and_slide()
	_accumulate_steps(before, speed)
	_watch_stuck(horizontal, delta)


## BUG-024: sobe um degrau de até STEP_HEIGHT_M quando o movimento horizontal do tick bate numa face não horizontal de
## geometria estática. Só move o corpo se houver espaço acima, à frente, e piso (normal de chão) no alto. Devolve se
## subiu.
func _try_step_up(motion: Vector3) -> bool:
	var start: Transform3D = global_transform
	var blocked: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(start, motion, blocked):
		return false
	if blocked.get_normal().y >= FLOOR_NORMAL_MIN_Y or not _is_static_world(blocked.get_collider()):
		return false
	var up: Vector3 = Vector3.UP * STEP_HEIGHT_M
	var raised: Transform3D = start.translated(up)
	var up_hit: KinematicCollision3D = KinematicCollision3D.new()
	if test_move(start, up, up_hit):
		raised = start.translated(up_hit.get_travel())
	var probe: Vector3 = motion.normalized() * maxf(motion.length(), STEP_PROBE_M)
	if test_move(raised, probe):
		return false
	var forward: Transform3D = raised.translated(probe)
	var drop: Vector3 = Vector3.DOWN * (raised.origin.y - start.origin.y + STEP_DOWN_EXTRA_M)
	var down_hit: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(forward, drop, down_hit):
		return false
	if down_hit.get_normal().y < FLOOR_NORMAL_MIN_Y:
		return false
	var landing: Transform3D = forward.translated(down_hit.get_travel())
	var rise: float = landing.origin.y - start.origin.y
	if rise <= STEP_MIN_RISE_M or rise > STEP_HEIGHT_M + 0.001:
		return false
	global_transform = landing
	return true


## Geometria estática do mundo (camada 1): degrau, piso, parede. Objetos dinâmicos (camada 2) não viram degrau.
func _is_static_world(collider: Object) -> bool:
	var body: StaticBody3D = collider as StaticBody3D
	return body != null and (body.collision_layer & WORLD_STATIC_MASK) != 0


## BUG-017 e BUG-023: tentando andar sem sair do lugar, fora de uma passagem de porta e de um desvio, por
## STUCK_TIMEOUT_S.
func _watch_stuck(desired: Vector3, delta: float) -> void:
	if desired.length() <= SPEED_EPSILON or _passage != DoorPassage.NONE or _detour_active:
		_stuck_s = 0.0
		_stuck_anchor = global_position
		return
	if _flat_distance(global_position, _stuck_anchor) >= STUCK_MOVE_M:
		_stuck_s = 0.0
		_stuck_anchor = global_position
		return
	_stuck_s += delta
	if _stuck_s >= STUCK_TIMEOUT_S:
		_stuck_s = 0.0
		_stuck_anchor = global_position
		_recover_from_stuck(desired)


## Recuperação de travamento, na ordem do cabeçalho de STUCK_TIMEOUT_S.
func _recover_from_stuck(desired: Vector3) -> void:
	if _suspend_nearest_door_link(true):
		return
	if _flat_distance(_nav_target, _detour_target) > TARGET_EPSILON_M \
			or _flat_distance(global_position, _last_stuck_at) > DETOUR_RESET_M:
		_detours = 0
		_detour_target = _nav_target
	_last_stuck_at = global_position
	if _detours < MAX_DETOURS:
		_detours += 1
		if _start_detour(desired, _detours % 2 == 1):
			return
	_detours = 0
	if not _suspend_nearest_door_link(false) and _world_query != null and _has_nav_target:
		_world_query.mark_blocked(_nav_target, BLOCKED_TARGET_S)
	_has_nav_target = false
	_start_back_off(desired)


## Desvio para um lado livre (o primeiro lado alterna a cada tentativa); sem lado livre, para trás. Devolve se começou.
func _start_detour(desired: Vector3, right_first: bool) -> bool:
	var forward: Vector3 = Vector3(desired.x, 0.0, desired.z).normalized()
	if forward.is_zero_approx():
		return false
	var right: Vector3 = forward.cross(Vector3.UP)
	var side: float = 1.0 if right_first else -1.0
	if _begin_detour_if_free(right * side * DETOUR_SIDE_M - forward * DETOUR_BACK_M):
		return true
	if _begin_detour_if_free(-right * side * DETOUR_SIDE_M - forward * DETOUR_BACK_M):
		return true
	return _start_back_off(desired)


## Recuo de DOOR_RETREAT_M contra a direção em que estava preso, se o espaço estiver livre.
func _start_back_off(desired: Vector3) -> bool:
	var forward: Vector3 = Vector3(desired.x, 0.0, desired.z).normalized()
	if forward.is_zero_approx():
		return false
	return _begin_detour_if_free(-forward * DOOR_RETREAT_M)


func _begin_detour_if_free(offset: Vector3) -> bool:
	if test_move(global_transform.translated(Vector3.UP * DETOUR_PROBE_LIFT_M), offset):
		return false
	_detour_point = global_position + offset
	_detour_active = true
	_detour_s = 0.0
	return true


## Movimento do desvio: até o ponto (ou DETOUR_TIMEOUT_S); no fim, pede caminho novo a partir de onde está.
func _detour_motion(speed: float, delta: float) -> Vector3:
	_detour_s += delta
	if _flat_distance(global_position, _detour_point) <= DOOR_ARRIVE_M or _detour_s >= DETOUR_TIMEOUT_S:
		_end_detour()
		_has_nav_target = false
		return Vector3.ZERO
	return _toward(_detour_point, maxf(speed, RETREAT_SPEED_MS))


func _end_detour() -> void:
	_detour_active = false
	_detour_s = 0.0


## Suspende o link de porta habilitado mais próximo (até STUCK_LINK_RADIUS_M). only_jammed: só se a porta dele está
## travada (painel parado no meio do arco). Devolve se suspendeu.
func _suspend_nearest_door_link(only_jammed: bool) -> bool:
	var nearest: NavigationLink3D = null
	var best: float = STUCK_LINK_RADIUS_M
	for link: NavigationLink3D in _scope_door_links():
		if not link.enabled:
			continue
		if only_jammed and not _door_jammed(_door_for_link(link)):
			continue
		var start: Vector3 = link.global_transform * link.start_position
		var end: Vector3 = link.global_transform * link.end_position
		var distance: float = _flat_distance(global_position, (start + end) * 0.5)
		if distance <= best:
			best = distance
			nearest = link
	if nearest == null:
		return false
	_suspend_link(nearest)
	return true


## Links de porta (meta door_id) do nível do inimigo, lidos uma vez.
func _scope_door_links() -> Array[NavigationLink3D]:
	if _door_links_ready:
		return _door_links
	_door_links_ready = true
	var scope: Node = _scope()
	if scope == null:
		return _door_links
	for node: Node in scope.find_children("*", "NavigationLink3D", true, false):
		var link: NavigationLink3D = node as NavigationLink3D
		if link != null and link.has_meta(DOOR_LINK_META):
			_door_links.append(link)
	return _door_links


func _toward(point: Vector3, speed: float) -> Vector3:
	var flat: Vector3 = Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	if flat.length() <= SPEED_EPSILON:
		return Vector3.ZERO
	return flat.normalized() * speed


## Estado da passagem por porta a cada tick. Link de porta que o agente alcançou (link_reached) aciona a passagem.
func _update_passage() -> void:
	if _door_id == &"":
		_passage = DoorPassage.NONE
		return
	var door: Door = _door_for(_door_id)
	if door == null or door.get_state() == Door.State.LOCKED:
		_clear_passage()
		return
	if door.get_state() == Door.State.CLOSED:
		_open_door(door)
	if door.is_moving():
		if door.is_blocked():
			_begin_retreat()
		elif _passage != DoorPassage.RETREAT:
			_passage = DoorPassage.WAIT
		return
	_clear_passage()


## Porta bloqueada pelo inimigo: recua para fora do arco do painel (uma vez por bloqueio).
func _begin_retreat() -> void:
	if not _has_retreat:
		var away: Vector3 = Vector3(_door_entry.x - _door_mid.x, 0.0, _door_entry.z - _door_mid.z)
		if away.length() <= SPEED_EPSILON:
			_passage = DoorPassage.WAIT
			return
		_retreat_point = _door_entry + away.normalized() * DOOR_RETREAT_M
		_has_retreat = true
	_passage = DoorPassage.RETREAT


func _open_door(door: Door) -> void:
	var context: InteractionContext = InteractionContext.new()
	context.actor = self
	context.held = false
	door.interact(context)


func _clear_passage() -> void:
	_door_id = &""
	_passage = DoorPassage.NONE
	_has_retreat = false
	_passage_s = 0.0
	_door_link = null


## BUG-017: a porta não abriu a tempo. Desliga o link dela por um tempo e pede um caminho novo.
func _give_up_passage() -> void:
	var link: NavigationLink3D = _door_link
	_clear_passage()
	_suspend_link(link)
	_has_nav_target = false


## Desliga o link e agenda o religamento: LINK_SUSPEND_S, dobrando a cada suspensão seguida do mesmo link (até
## LINK_SUSPEND_MAX_S). Suspensão a mais de LINK_STRIKE_MEMORY_S do último religamento recomeça a contagem.
func _suspend_link(link: NavigationLink3D) -> void:
	if link == null or not is_instance_valid(link) or not link.enabled:
		return
	var now: float = _now_s()
	var key: int = link.get_instance_id()
	var strikes: int = 1
	if _link_strikes.has(key):
		var record: Array = _link_strikes[key] as Array
		if now - float(record[1]) <= LINK_STRIKE_MEMORY_S:
			strikes = int(record[0]) + 1
	_link_strikes[key] = [strikes, now]
	var seconds: float = minf(LINK_SUSPEND_S * pow(2.0, float(strikes - 1)), LINK_SUSPEND_MAX_S)
	link.enabled = false
	_suspended_links.append([link, now + seconds])
	_has_nav_target = false


## Religa os links suspensos cujo tempo passou e cuja porta não está travada (BUG-017 v2: com o objeto no arco, o link
## fica desligado até a porta destravar). Porta trancada: o link fica com o EnemyDoorLinkGate e sai da lista.
func _resume_suspended_links() -> void:
	if _suspended_links.is_empty():
		return
	var now: float = _now_s()
	var keep: Array = []
	for entry: Array in _suspended_links:
		var link: NavigationLink3D = entry[0] as NavigationLink3D
		if link == null or not is_instance_valid(link):
			continue
		var door: Door = _door_for_link(link)
		if now < float(entry[1]) or _door_jammed(door):
			keep.append(entry)
			continue
		if door == null or door.get_state() != Door.State.LOCKED:
			link.enabled = true
			var key: int = link.get_instance_id()
			if _link_strikes.has(key):
				(_link_strikes[key] as Array)[1] = now
	_suspended_links = keep


## reset_to: religa os links que este inimigo desligou (menos os de porta trancada) e esquece as suspensões.
func _restore_suspended_links() -> void:
	for entry: Array in _suspended_links:
		var link: NavigationLink3D = entry[0] as NavigationLink3D
		if link == null or not is_instance_valid(link):
			continue
		var door: Door = _door_for_link(link)
		if door == null or door.get_state() != Door.State.LOCKED:
			link.enabled = true
	_suspended_links.clear()
	_link_strikes.clear()


## Porta travada: o painel quer andar mas está parado por um corpo no arco (Door.is_moving e is_blocked) que não é este
## inimigo. BUG-017 v3 (QA F4-011): confinado no quintal, o Observer parava no ponto 00, dentro do giro do painel;
## retirado o objeto, o painel batia nele e a porta seguia "travada" por ele: o link nunca voltava. Travada por ele
## mesmo, o link volta, ele anda, e o painel termina de abrir.
func _door_jammed(door: Door) -> bool:
	return door != null and door.is_moving() and door.is_blocked() and door.get_blocker() != self


func _door_for_link(link: NavigationLink3D) -> Door:
	return _door_for(StringName(str(link.get_meta(DOOR_LINK_META, ""))))


## NavigationAgent3D.link_reached: o agente chegou a um link. Só porta (metadado door_id) interessa; outros links são
## atravessados sem parar. A passagem começa com a posição de entrada e o centro do link (o vão).
func _on_link_reached(details: Dictionary) -> void:
	var link: NavigationLink3D = _link_from_details(details)
	if link == null or not link.has_meta(DOOR_LINK_META):
		return
	var door_id: StringName = StringName(str(link.get_meta(DOOR_LINK_META)))
	if door_id == _door_id:
		return
	_door_id = door_id
	_door_entry = global_position
	var start: Vector3 = link.global_transform * link.start_position
	var end: Vector3 = link.global_transform * link.end_position
	_door_mid = (start + end) * 0.5
	_has_retreat = false
	_passage = DoorPassage.WAIT
	_passage_s = 0.0
	_door_link = link


## Link do details (chave "owner" do NavigationAgent3D). Sem o nó, null.
func _link_from_details(details: Dictionary) -> NavigationLink3D:
	var owner_value: Variant = details.get("owner")
	return owner_value as NavigationLink3D


## Porta do nível pelo door_id (Door com esse id no ramo do pai). Cache depois da primeira busca.
func _door_for(door_id: StringName) -> Door:
	if _doors.has(door_id):
		return _doors[door_id] as Door
	var found: Door = _find_door(_scope(), door_id)
	if found == null:
		Log.error(LOG_CATEGORY, "EnemyController '%s': porta '%s' não encontrada no nível" % [name, door_id])
		return null
	_doors[door_id] = found
	return found


func _find_door(node: Node, door_id: StringName) -> Door:
	if node == null:
		return null
	var door: Door = node as Door
	if door != null and door.door_id == door_id:
		return door
	for child: Node in node.get_children():
		var hit: Door = _find_door(child, door_id)
		if hit != null:
			return hit
	return null


## Fala do Observer: uma vez por transição (EnemyIntent.voice_line). Grito na perseguição (75 dB), fala (55 dB).
func _speak(voice_line: StringName) -> void:
	var level_db: float = NOISE_LEVELS.voice_talk_db
	if voice_line == EnemyBrain.VOICE_CHASE:
		level_db = NOISE_LEVELS.voice_shout_db
	_noise.emit_noise(Enums.NoiseCategory.VOICE, level_db, 0.0, voice_line)


## Inspeção de esconderijo (ENM-INV-2): pergunta ao esconderijo e guarda o resultado como percept para o próximo tick.
## Chamada pelo tick quando o intent pede (inspect_hideable); pública para os testes de AI-08.
func inspect_hideable(persist_id: StringName) -> void:
	var hideable: Node3D = _find_hideable(persist_id)
	if hideable == null:
		Log.error(LOG_CATEGORY, "EnemyController '%s': esconderijo '%s' não encontrado" % [name, persist_id])
		return
	var found: bool = _ask_inspection(hideable)
	_pending_percepts.append_array(percepts_from_inspection(found, hideable.global_position, _now_s()))


func _find_hideable(persist_id: StringName) -> Node3D:
	var scope: Node = _scope()
	for node: Node in get_tree().get_nodes_in_group(HIDEABLE_GROUP):
		var hideable: Node3D = node as Node3D
		if hideable == null or scope == null or not scope.is_ancestor_of(hideable):
			continue
		if hideable.has_meta(PERSIST_META) and StringName(str(hideable.get_meta(PERSIST_META))) == persist_id:
			return hideable
	return null


## Chama inspect(by_enemy_id) do esconderijo. Sem o método: erro e nenhum percept.
func _ask_inspection(hideable: Node) -> bool:
	if not hideable.has_method(&"inspect"):
		Log.error(LOG_CATEGORY, "esconderijo '%s' sem inspect(by_enemy_id)" % [hideable.name])
		return false
	return bool(hideable.call(&"inspect", enemy_id))


## Passos: a cada stride percorrido no chão. Marcha pela velocidade comandada; superfície do piso sob o corpo.
func _accumulate_steps(from: Vector3, speed: float) -> void:
	if not is_on_floor():
		return
	var moved: float = _flat_distance(global_position, from)
	if moved <= 0.0:
		return
	_stride_m += moved
	var gait: StringName = gait_for_speed(speed)
	var stride: float = stride_for_gait(gait)
	if _stride_m < stride:
		return
	_stride_m -= stride
	_emit_step(gait)


func _emit_step(gait: StringName) -> void:
	var surface: StringName = _surface_under()
	var sound: StringName = StringName("footstep_" + String(surface))
	if gait == RUN_GAIT:
		_noise.emit_noise(Enums.NoiseCategory.RUNNING, NOISE_LEVELS.running_level(_level_surface(surface)), 0.0, sound)
		return
	_noise.emit_noise(Enums.NoiseCategory.FOOTSTEP, NOISE_LEVELS.footstep_level(gait, _level_surface(surface)), 0.0, sound)


## Superfície do NoiseLevels: madeira ("wood") é madeira solta (+6 dB); os demais valem como estão.
static func _level_surface(surface: StringName) -> StringName:
	if surface == &"wood":
		return &"wood_loose"
	return surface


func _surface_under() -> StringName:
	var origin: Vector3 = global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin + Vector3.UP * 0.05, origin + Vector3.DOWN * 0.15, WORLD_STATIC_MASK, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return DEFAULT_SURFACE
	var collider: Object = hit.get("collider") as Object
	if collider == null or not collider.has_meta(SURFACE_META):
		return DEFAULT_SURFACE
	return normalise_surface(StringName(str(collider.get_meta(SURFACE_META))))


## Estado mudou: sinal local, e EventBus para a telemetria (chase_started / chase_ended).
func _update_state_events() -> void:
	var now: Enums.EnemyState = _brain.state
	if now == _known_state:
		return
	var old: Enums.EnemyState = _known_state
	_known_state = now
	state_changed.emit(old, now)
	if now == Enums.EnemyState.CHASE:
		EventBus.chase_started.emit(enemy_id)
	if old == Enums.EnemyState.CHASE:
		EventBus.chase_ended.emit(enemy_id)


func _on_capture_area_caught() -> void:
	EventBus.player_captured.emit(enemy_id)
	player_caught.emit()


## Escopo do inimigo: o pai (o nível). Marcadores, portas e outros nós do ramo são procurados aqui.
func _scope() -> Node:
	return get_parent() if get_parent() != null else self


func _collect_route() -> PackedVector3Array:
	var by_order: Dictionary = {}
	var scope: Node = _scope()
	for node: Node in get_tree().get_nodes_in_group(PATROL_GROUP):
		var marker: Node3D = node as Node3D
		if marker == null or scope == null or not scope.is_ancestor_of(marker):
			continue
		if not marker.has_meta(ROUTE_META) or StringName(str(marker.get_meta(ROUTE_META))) != route_id:
			continue
		var order: int = int(marker.get_meta(ORDER_META, -1))
		if by_order.has(order):
			Log.error(LOG_CATEGORY, "rota '%s': ordem %d repetida em '%s'" % [route_id, order, marker.name])
		by_order[order] = marker.global_position
	var orders: Array[int] = []
	orders.assign(by_order.keys())
	orders.sort()
	var route: PackedVector3Array = PackedVector3Array()
	for order: int in orders:
		route.append(by_order[order] as Vector3)
	return route


func _now_s() -> float:
	return float(Engine.get_physics_frames()) / float(maxi(Engine.physics_ticks_per_second, 1))


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
