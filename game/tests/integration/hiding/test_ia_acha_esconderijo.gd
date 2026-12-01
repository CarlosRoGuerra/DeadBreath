extends TestCase
## F5-002: a IA e o esconderijo real. (1) EnemyWorldQuery.hideables_near devolve os esconderijos do nível no raio, com
## persist_id e posição, sem dado de ocupação (AI-06). (2) AI-08 com esconderijo real: inspeção que acha gera exatamente
## um VisualPercept na posição do esconderijo; sem jogador, nenhum. (3) Captura de quem é achado: a saída é forçada, o
## jogador fica junto do inimigo e a captura acontece. Autor: Gameplay Engineer + AI Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")
const EnemyWorld := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const PlayerWorld := preload("res://tests/integration/player/fixtures/player_world.gd")
const OBSERVER_SCENE: PackedScene = preload("res://content/enemies/observer.tscn")
const SETTLE_FRAMES: int = 10
const CAPTURE_MAX_FRAMES: int = 300
const POINT_ROUTE: StringName = &"hide_ai"
const HIDE_A: StringName = &"hide_a"
const HIDE_B: StringName = &"hide_b"


func _enemy_at(root: Node3D, at: Vector3, route_point: Vector3) -> EnemyController:
	EnemyWorld.add_route(root, POINT_ROUTE, PackedVector3Array([route_point]))
	var enemy: EnemyController = OBSERVER_SCENE.instantiate() as EnemyController
	enemy.route_id = POINT_ROUTE
	enemy.position = at
	root.add_child(enemy)
	return enemy


func _query_for(root: Node3D, enemy: EnemyController) -> EnemyWorldQuery:
	return EnemyWorldQuery.new(enemy, root.get_world_3d().get_navigation_map(), RandomNumberGenerator.new())


func test_hideables_near_devolve_os_do_nivel_no_raio() -> void:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	var near: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(2.0, 0.0, 0.0), HIDE_A)
	Fx.spawn_hideable(root, &"under_bed", Vector3(30.0, 0.0, 0.0), HIDE_B)
	var enemy: EnemyController = _enemy_at(root, Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	var query: EnemyWorldQuery = _query_for(root, enemy)
	var found: Array[HideableInfo] = query.hideables_near(Vector3.ZERO, 5.0)
	assert_eq(found.size(), 1, "só o esconderijo dentro do raio de 5 m")
	if found.size() == 1:
		assert_eq(found[0].persist_id, HIDE_A, "o persist_id vem da meta")
		assert_true(found[0].position.is_equal_approx(near.global_position), "a posição é a do esconderijo")


func test_hideables_near_nao_muda_com_a_ocupacao() -> void:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(2.0, 0.0, 0.0), HIDE_A)
	var enemy: EnemyController = _enemy_at(root, Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	var query: EnemyWorldQuery = _query_for(root, enemy)
	var empty_answer: Array[HideableInfo] = query.hideables_near(Vector3.ZERO, 5.0)
	hideable.occupy()
	var occupied_answer: Array[HideableInfo] = query.hideables_near(Vector3.ZERO, 5.0)
	assert_eq(empty_answer.size(), occupied_answer.size(), "mesma quantidade vazio ou ocupado")
	if empty_answer.size() == 1 and occupied_answer.size() == 1:
		assert_eq(empty_answer[0].persist_id, occupied_answer[0].persist_id, "mesmo id")
		assert_true(empty_answer[0].position.is_equal_approx(occupied_answer[0].position), "mesma posição")


func test_hideables_near_ignora_esconderijo_de_outro_nivel() -> void:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	var other: Node3D = Node3D.new()
	root.get_parent().add_child(other)
	Fx.spawn_hideable(other, &"wardrobe", Vector3(1.0, 0.0, 0.0), HIDE_B)
	var enemy: EnemyController = _enemy_at(root, Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	var query: EnemyWorldQuery = _query_for(root, enemy)
	assert_eq(query.hideables_near(Vector3.ZERO, 5.0).size(), 0, "fora do nível do inimigo, não aparece")
	other.queue_free()


func test_ai08_com_esconderijo_real_ocupado_gera_um_percept() -> void:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(2.0, 0.0, 0.0), HIDE_A)
	var enemy: EnemyController = _enemy_at(root, Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	await wait_physics_frames(SETTLE_FRAMES)
	hideable.occupy()
	enemy.inspect_hideable(HIDE_A)
	await wait_physics_frames(1)
	var batch: PerceptBatch = enemy.last_batch()
	assert_not_null(batch, "há lote de percepts")
	if batch != null:
		assert_eq(batch.visual.size(), 1, "achou: exatamente um VisualPercept")
		if batch.visual.size() == 1:
			assert_true(batch.visual[0].position.is_equal_approx(hideable.global_position),
				"o percept está na posição do esconderijo")


func test_ai08_com_esconderijo_real_vazio_nao_gera_percept() -> void:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	Fx.spawn_hideable(root, &"wardrobe", Vector3(2.0, 0.0, 0.0), HIDE_A)
	var enemy: EnemyController = _enemy_at(root, Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	await wait_physics_frames(SETTLE_FRAMES)
	enemy.inspect_hideable(HIDE_A)
	await wait_physics_frames(1)
	var batch: PerceptBatch = enemy.last_batch()
	assert_not_null(batch, "há lote de percepts")
	if batch != null:
		assert_eq(batch.visual.size(), 0, "vazio: nenhum percept")


func test_achado_e_forcado_para_fora_e_capturado() -> void:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	Fx.add_lamp(root, Vector3(0.0, 0.0, -4.0))
	var player: PlayerRoot = PlayerWorld.spawn_player(root, Vector3(0.0, 0.0, -4.0))
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(0.0, 0.0, -4.0), HIDE_A)
	# Inimigo a 1,5 m da aproximação, de frente para o esconderijo: perto o bastante para confirmar pela visão logo após a
	# saída forçada (a visão de perto tem piso de luz, D5-01).
	var enemy: EnemyController = _enemy_at(root, Vector3(0.0, 0.0, -2.5), Vector3(0.0, 0.0, -2.5))
	var caught: Array[bool] = [false]
	enemy.player_caught.connect(func() -> void: caught[0] = true)
	await wait_physics_frames(SETTLE_FRAMES)
	player.request_hide(hideable)
	await wait_physics_frames(2)
	assert_true(player.get_hiding().is_hidden(), "escondido antes da inspeção")
	enemy.inspect_hideable(HIDE_A)
	await wait_physics_frames(1)
	assert_false(player.get_hiding().is_hidden(), "achado: a saída é forçada")
	assert_false(hideable.is_occupied(), "o esconderijo fica livre")
	var frames: int = 0
	while not caught[0] and frames < CAPTURE_MAX_FRAMES:
		await wait_physics_frames(1)
		frames += 1
	assert_true(caught[0], "achado e perto do inimigo: a captura acontece (em %d quadros)" % frames)
