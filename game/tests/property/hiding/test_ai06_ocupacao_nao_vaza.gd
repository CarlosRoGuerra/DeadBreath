extends TestCase
## AI-06 com esconderijo (TEST_PLAN §2.5; F5-002): a ocupação do esconderijo não chega à IA. Pares de execuções com a
## mesma semente, o mesmo percurso de patrulha que passa perto de um guarda-roupa, o jogador em posições diferentes
## (fora de visão e silencioso) e o guarda-roupa vazio numa execução e ocupado na outra. Enquanto nenhum percept chega,
## o EnemyIntent tem de ser idêntico em todos os ticks. Controle positivo: com o jogador visível, o intent muda.
## Autor: AI Engineer + Gameplay Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")
const EnemyWorld := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const OBSERVER_SCENE: PackedScene = preload("res://content/enemies/observer.tscn")
const PAIRS: int = 20
const TICKS: int = 150
const SETTLE_FRAMES: int = 3
const MAX_SETTLE_FRAMES: int = 60
const BASE_SEED: int = 2600
const NEAR_M: float = 23.0
const FAR_M: float = 30.0
const ROUTE_HALF_M: float = 4.0
const HIDE_AT: Vector3 = Vector3(-6.0, 0.0, -6.0)
const ROUTE_ID: StringName = &"ai06_hide"


## Uma execução: o Observer com a semente dada, o guarda-roupa (vazio ou ocupado) perto da rota e o jogador em
## player_at, fora de visão. Devolve os intents dos ticks e se algum percept apareceu.
func _run(brain_seed: int, player_at: Vector3, occupied: bool) -> Dictionary:
	var world: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(world, 40.0)
	var route: PackedVector3Array = PackedVector3Array([Vector3(-ROUTE_HALF_M, 0.0, -ROUTE_HALF_M),
		Vector3(ROUTE_HALF_M, 0.0, -ROUTE_HALF_M), Vector3(ROUTE_HALF_M, 0.0, ROUTE_HALF_M),
		Vector3(-ROUTE_HALF_M, 0.0, ROUTE_HALF_M)])
	EnemyWorld.add_route(world, ROUTE_ID, route)
	var hideable: Hideable = Fx.spawn_hideable(world, &"wardrobe", HIDE_AT, &"hide_ai06")
	if occupied:
		hideable.occupy()
	EnemyWorld.add_target(world, player_at, true)
	var enemy: EnemyController = OBSERVER_SCENE.instantiate() as EnemyController
	enemy.route_id = ROUTE_ID
	enemy.brain_seed = brain_seed
	world.add_child(enemy)
	await wait_physics_frames(SETTLE_FRAMES)
	var guard: int = 0
	while enemy.last_intent() == null and guard < MAX_SETTLE_FRAMES:
		await wait_physics_frames(1)
		guard += 1
	var intents: Array[EnemyIntent] = []
	var percepts_seen: bool = false
	for _tick: int in range(TICKS):
		await wait_physics_frames(1)
		var batch: PerceptBatch = enemy.last_batch()
		if batch != null and (batch.visual.size() > 0 or batch.heard.size() > 0):
			percepts_seen = true
		intents.append(enemy.last_intent())
	await release_and_flush(world.get_parent())
	return {"intents": intents, "percepts": percepts_seen}


## Posição do jogador fora de visão: de NEAR_M a FAR_M da origem, direção sorteada.
func _far_position(rng: RandomNumberGenerator) -> Vector3:
	var angle: float = rng.randf() * TAU
	var distance: float = rng.randf_range(NEAR_M, FAR_M)
	return Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)


## Índice do primeiro tick em que os intents diferem em algum campo; -1 se forem idênticos.
func _first_difference(a: Array[EnemyIntent], b: Array[EnemyIntent]) -> int:
	if a.size() != b.size():
		return 0
	for index: int in range(a.size()):
		var left: EnemyIntent = a[index]
		var right: EnemyIntent = b[index]
		if left == null or right == null:
			return index
		if left.move_target != right.move_target or left.move_speed != right.move_speed \
				or left.look_target != right.look_target or left.inspect_hideable != right.inspect_hideable \
				or left.voice_line != right.voice_line:
			return index
	return -1


func test_ai06_guarda_roupa_vazio_ou_ocupado_da_o_mesmo_intent() -> void:
	var placer: RandomNumberGenerator = RandomNumberGenerator.new()
	placer.seed = BASE_SEED
	var differing_pairs: int = 0
	var seen_percepts: int = 0
	for pair: int in range(PAIRS):
		var seed_value: int = BASE_SEED + pair
		var position_empty: Vector3 = _far_position(placer)
		var position_occupied: Vector3 = _far_position(placer)
		var empty_run: Dictionary = await _run(seed_value, position_empty, false)
		var occupied_run: Dictionary = await _run(seed_value, position_occupied, true)
		if empty_run["percepts"] or occupied_run["percepts"]:
			seen_percepts += 1
		var difference: int = _first_difference(empty_run["intents"], occupied_run["intents"])
		if difference >= 0:
			differing_pairs += 1
			note("par %d (semente %d) difere no tick %d" % [pair, seed_value, difference])
	assert_eq(seen_percepts, 0, "AI-06: nenhum percept em nenhuma execução (o jogador está fora de visão)")
	assert_eq(differing_pairs, 0, "AI-06: vazio e ocupado dão EnemyIntent idêntico em %d pares" % PAIRS)


func test_controle_jogador_visivel_muda_o_intent() -> void:
	# Controle: com o jogador visível a 8 m, o intent tem de mudar (o comparador enxerga diferença quando ela existe).
	var seen: Dictionary = await _run(BASE_SEED, Vector3(0.0, 0.0, -8.0), false)
	var hidden: Dictionary = await _run(BASE_SEED, Vector3(0.0, 0.0, 30.0), false)
	assert_true(seen["percepts"], "controle: com o jogador visível há percept")
	assert_true(_first_difference(seen["intents"], hidden["intents"]) >= 0, "controle: o intent muda com o jogador visível")
