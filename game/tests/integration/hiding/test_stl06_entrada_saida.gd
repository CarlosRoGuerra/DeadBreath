extends TestCase
## STL-06 (TEST_PLAN §2.5; F5-002): entrar e sair de esconderijo. Entrar ou sair à vista do Observer é descoberta (o
## VisionSensor vê o jogador antes de a ocultação valer); fora da visão, não; os ruídos de entrada e de saída são
## emitidos. Mundo real: PlayerRoot, Observer de produção, Hideable greybox e AcousticWorld.
##
## Ordem do tick (COMPONENT_CONTRACTS §1): o jogador (-90) lê a ocultação no começo do tick; a interação que entra ou sai
## roda no fim do mesmo tick. O gatilho deste teste tem prioridade -60 (entre o jogador e o inimigo, -40): reproduz a
## ordem real. Assim, quem entra é visto no próprio tick da entrada, e a ocultação vale no tick seguinte.
## Autor: Gameplay Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")
const EnemyWorld := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const PlayerWorld := preload("res://tests/integration/player/fixtures/player_world.gd")
const OBSERVER_SCENE: PackedScene = preload("res://content/enemies/observer.tscn")
const SETTLE_FRAMES: int = 10
const ARRIVE_MAX_FRAMES: int = 240
const WATCH_FRAMES: int = 40
const TRIGGER_PRIORITY: int = -60
const ROUTE_ID: StringName = &"stl06"
const FURNITURE_LEVEL_DB: float = 55.0
const CAMERA_HEIGHT_M: float = 1.65

## Gatilho de física: executa uma ação no tick de física (prioridade -60) e depois se desliga.
class Trigger extends Node:
	var action: Callable = Callable()
	var fired: int = 0

	func _physics_process(_delta: float) -> void:
		if fired > 0 or not action.is_valid():
			return
		fired += 1
		action.call()


var _noise_events: Array[NoiseEvent] = []


func _on_resolved(event: NoiseEvent, _result: PropagationResult) -> void:
	_noise_events.append(event)


## Cena: piso, uma luz sobre o esconderijo, o jogador de frente para o Observer (olhando para -Z), o esconderijo e o
## Observer parado a 1 m à frente do jogador. Com wall, uma parede corta a linha de visão a meio caminho.
func _scene(wall: bool) -> Dictionary:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	Fx.add_lamp(root, Vector3(0.0, 0.0, -4.0))
	var player: PlayerRoot = PlayerWorld.spawn_player(root, Vector3(0.0, 0.0, -4.0))
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(0.0, 0.0, -4.0), &"hide_stl06")
	var world: AcousticWorld = EnemyWorld.add_acoustic_world(root, player.get_camera())
	world.noise_resolved_for_player.connect(_on_resolved)
	if wall:
		EnemyWorld.add_wall(root, Vector3(0.0, 1.5, -2.5), Vector3(8.0, 3.0, 0.2))
	# Marcador de rota: um só ponto a 1 m à frente do Observer. Ele anda até lá e fica olhando para -Z.
	EnemyWorld.add_route(root, ROUTE_ID, PackedVector3Array([Vector3(0.0, 0.0, -1.0)]))
	var enemy: EnemyController = OBSERVER_SCENE.instantiate() as EnemyController
	enemy.route_id = ROUTE_ID
	enemy.position = Vector3.ZERO
	root.add_child(enemy)
	return {"root": root, "player": player, "hideable": hideable, "enemy": enemy, "world": world}


func _trigger(root: Node3D, action: Callable) -> Trigger:
	var trigger: Trigger = Trigger.new()
	trigger.process_physics_priority = TRIGGER_PRIORITY
	trigger.action = action
	root.add_child(trigger)
	return trigger


## Espera o Observer chegar ao ponto da rota e ver o jogador (um percept visual). Devolve se viu.
func _wait_until_sees(enemy: EnemyController) -> bool:
	for _frame: int in range(ARRIVE_MAX_FRAMES):
		await wait_physics_frames(1)
		var batch: PerceptBatch = enemy.last_batch()
		if batch != null and batch.visual.size() > 0:
			return true
	return false


func _visual_count(enemy: EnemyController) -> int:
	var batch: PerceptBatch = enemy.last_batch()
	if batch == null:
		return 0
	return batch.visual.size()


func test_entrar_a_vista_do_observer_e_descoberta() -> void:
	var parts: Dictionary = _scene(false)
	var root: Node3D = parts["root"] as Node3D
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var hideable: Hideable = parts["hideable"] as Hideable
	var enemy: EnemyController = parts["enemy"] as EnemyController
	await wait_physics_frames(SETTLE_FRAMES)
	assert_true(await _wait_until_sees(enemy), "antes da entrada, o Observer vê o jogador")
	var trigger: Trigger = _trigger(root, func() -> void: player.request_hide(hideable))
	await wait_physics_frames(1)
	assert_eq(trigger.fired, 1, "a entrada foi disparada no tick do jogador")
	assert_true(hideable.is_occupied() and player.get_hiding().is_hidden(), "o jogador entrou no esconderijo")
	assert_true(_visual_count(enemy) > 0, "entrar à vista: o VisionSensor vê o jogador no tick da entrada (descoberta)")
	var seen_after: int = 0
	for _frame: int in range(WATCH_FRAMES):
		await wait_physics_frames(1)
		seen_after += _visual_count(enemy)
	assert_eq(seen_after, 0, "escondido, nenhum percept visual nos ticks seguintes")


func test_entrar_fora_da_visao_nao_e_descoberto() -> void:
	var parts: Dictionary = _scene(true)
	var root: Node3D = parts["root"] as Node3D
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var hideable: Hideable = parts["hideable"] as Hideable
	var enemy: EnemyController = parts["enemy"] as EnemyController
	await wait_physics_frames(SETTLE_FRAMES)
	# Com a parede no meio, o Observer não vê o jogador em nenhum tick de espera.
	var seen_before: int = 0
	for _frame: int in range(WATCH_FRAMES):
		await wait_physics_frames(1)
		seen_before += _visual_count(enemy)
	assert_eq(seen_before, 0, "com a parede, o Observer não vê o jogador")
	var trigger: Trigger = _trigger(root, func() -> void: player.request_hide(hideable))
	await wait_physics_frames(1)
	assert_eq(trigger.fired, 1, "a entrada foi disparada")
	assert_eq(_visual_count(enemy), 0, "entrar fora da visão: nenhuma descoberta no tick da entrada")
	assert_true(player.get_hiding().is_hidden(), "o jogador entrou")


func test_sair_a_vista_do_observer_e_descoberta() -> void:
	var parts: Dictionary = _scene(false)
	var root: Node3D = parts["root"] as Node3D
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var hideable: Hideable = parts["hideable"] as Hideable
	var enemy: EnemyController = parts["enemy"] as EnemyController
	await wait_physics_frames(SETTLE_FRAMES)
	assert_true(await _wait_until_sees(enemy), "o Observer vê o jogador antes de entrar")
	var enter: Trigger = _trigger(root, func() -> void: player.request_hide(hideable))
	await wait_physics_frames(1)
	assert_eq(enter.fired, 1, "entrada")
	# Escondido por alguns ticks: o Observer não vê o jogador.
	var hidden_seen: int = 0
	for _frame: int in range(WATCH_FRAMES):
		await wait_physics_frames(1)
		hidden_seen += _visual_count(enemy)
	assert_eq(hidden_seen, 0, "escondido, o Observer não vê o jogador")
	var leave: Trigger = _trigger(root, func() -> void: player.request_hide(hideable))
	await wait_physics_frames(1)
	assert_eq(leave.fired, 1, "saída disparada no tick do jogador")
	assert_false(player.get_hiding().is_hidden(), "o jogador saiu")
	# A ocultação some no tick seguinte à saída: o Observer vê o jogador de novo.
	await wait_physics_frames(1)
	assert_true(_visual_count(enemy) > 0, "sair à vista: descoberta no tick seguinte à saída")


func test_ruidos_de_entrada_e_saida_sao_emitidos() -> void:
	var parts: Dictionary = _scene(false)
	var root: Node3D = parts["root"] as Node3D
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var hideable: Hideable = parts["hideable"] as Hideable
	await wait_physics_frames(SETTLE_FRAMES)
	_noise_events.clear()
	var enter: Trigger = _trigger(root, func() -> void: player.request_hide(hideable))
	await wait_physics_frames(2)
	assert_eq(enter.fired, 1, "entrada")
	var entry_events: int = 0
	for event: NoiseEvent in _noise_events:
		if event.category == Enums.NoiseCategory.FURNITURE and absf(event.intensity_db - FURNITURE_LEVEL_DB) < 0.001:
			entry_events += 1
	assert_eq(entry_events, 1, "um ruído de entrada (FURNITURE, 55 dB)")
	_noise_events.clear()
	var leave: Trigger = _trigger(root, func() -> void: player.request_hide(hideable))
	await wait_physics_frames(2)
	assert_eq(leave.fired, 1, "saída")
	var exit_events: int = 0
	for event: NoiseEvent in _noise_events:
		if event.category == Enums.NoiseCategory.FURNITURE and absf(event.intensity_db - FURNITURE_LEVEL_DB) < 0.001:
			exit_events += 1
	assert_eq(exit_events, 1, "um ruído de saída (FURNITURE, 55 dB)")
	var own_source_events: int = 0
	for event: NoiseEvent in _noise_events:
		if String(event.source_id).begins_with(AcousticWorld.PLAYER_CAUSED_PREFIX):
			own_source_events += 1
	assert_eq(own_source_events, 1, "o ruído de saída sai com a fonte player_hideable (não assusta o jogador)")
