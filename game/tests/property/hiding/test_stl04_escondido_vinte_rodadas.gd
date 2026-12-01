extends TestCase
## STL-04 (TEST_PLAN §2.5; F5-002): jogador escondido, respiração calma, fora da visão → o inimigo passa a 2 m sem detectar,
## em 20 rodadas. Cada rodada é uma faixa do mundo: um guarda-roupa, um Observer com a sua rota a 2 m da porta e um alvo
## escondido (PerceivableTarget com a ocultação do HidingComponent e a luz do teste, a exposição máxima). A faixa 21 é o
## controle: o mesmo alvo sem esconderijo tem de ser visto, senão a ausência de percepts não prova nada.
## O alvo fica escondido sem PlayerRoot (o PlayerRoot é coberto pelo STL-06): aqui mede-se o efeito da ocultação na IA.
## Autor: Gameplay Engineer + AI Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")
const EnemyWorld := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const OBSERVER_SCENE: PackedScene = preload("res://content/enemies/observer.tscn")
const ROUNDS: int = 20
const CONTROL_LANE: int = 20
const CONTROL_X_M: float = 400.0
const LANE_SPACING_M: float = 10.0
const LANE_HALF_M: float = 3.0
const PASS_DISTANCE_M: float = 2.0
const TICKS: int = 300
const SETTLE_MAX_FRAMES: int = 120
const BASE_SEED: int = 4000


## As faixas escondidas ficam lado a lado a 10 m; o controle fica a 400 m, fora do alcance de visão (16 m) das outras.
func _lane_x(lane: int) -> float:
	if lane == CONTROL_LANE:
		return CONTROL_X_M
	return float(lane - ROUNDS / 2) * LANE_SPACING_M


func test_stl04_vinte_rodadas_escondido_nao_e_detectado() -> void:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 420.0)
	var enemies: Array[EnemyController] = []
	for lane: int in range(CONTROL_LANE + 1):
		var x: float = _lane_x(lane)
		var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(x, 0.0, 0.0), StringName("hide_lane_%d" % lane))
		# Escondido: o alvo fica dentro do guarda-roupa, com a ocultação do HidingComponent. Controle: o alvo fica na frente,
		# onde o Observer pode vê-lo, sem ocultação.
		if lane != CONTROL_LANE:
			var target: PerceivableTarget = EnemyWorld.add_target(root, hideable.get_hide_position(), true)
			var hiding: HidingComponent = HidingComponent.new()
			root.add_child(hiding)
			hiding.enter(hideable)
			target.set_concealment(hiding.get_concealment())
		else:
			EnemyWorld.add_target(root, hideable.get_approach_position(), true)
		var route_id: StringName = StringName("lane_%d" % lane)
		var from: Vector3 = Vector3(x - LANE_HALF_M, 0.0, PASS_DISTANCE_M)
		var to: Vector3 = Vector3(x + LANE_HALF_M, 0.0, PASS_DISTANCE_M)
		EnemyWorld.add_route(root, route_id, PackedVector3Array([from, to]))
		var enemy: EnemyController = OBSERVER_SCENE.instantiate() as EnemyController
		enemy.route_id = route_id
		enemy.brain_seed = BASE_SEED + lane
		enemy.position = from
		root.add_child(enemy)
		enemies.append(enemy)
	await wait_physics_frames(3)
	var guard: int = 0
	while guard < SETTLE_MAX_FRAMES and not _all_ticking(enemies):
		await wait_physics_frames(1)
		guard += 1
	var seen: Array[int] = []
	seen.resize(ROUNDS + 1)
	seen.fill(0)
	var chased: Array[int] = []
	chased.resize(ROUNDS + 1)
	chased.fill(0)
	for _tick: int in range(TICKS):
		await wait_physics_frames(1)
		for lane: int in range(enemies.size()):
			var enemy: EnemyController = enemies[lane]
			var batch: PerceptBatch = enemy.last_batch()
			if batch != null and batch.visual.size() > 0:
				seen[lane] += 1
			if enemy.get_state() == Enums.EnemyState.CHASE:
				chased[lane] += 1
	var detected_hidden: int = 0
	for lane: int in range(ROUNDS):
		if seen[lane] > 0 or chased[lane] > 0:
			detected_hidden += 1
	assert_eq(detected_hidden, 0, "STL-04: nas %d rodadas escondidas, nenhum percept visual e nenhuma perseguição" % ROUNDS)
	assert_true(seen[CONTROL_LANE] > 0, "controle: sem esconderijo, o Observer vê o alvo a 2 m (ticks com percept: %d)" % seen[CONTROL_LANE])
	note("STL-04 ticks com percept visual por faixa (0..19 escondido, 20 controle): %s" % str(seen))


func _all_ticking(enemies: Array[EnemyController]) -> bool:
	for enemy: EnemyController in enemies:
		if enemy.last_intent() == null:
			return false
	return true
