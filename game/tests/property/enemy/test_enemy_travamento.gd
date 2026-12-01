extends TestCase
## Correções da validação F4-011 v2 (Director, decisão D4-11): o inimigo não fica preso.
## - BUG-024: sobe degrau de até 0,3 m (o agent_max_climb da malha) em geometria estática; não sobe degrau mais alto
##   nem objeto dinâmico.
## - BUG-023: obstáculo que a malha não conhece (camada 2) é contornado por desvio; obstáculo que fecha o caminho faz
##   desistir do destino (o cérebro passa ao ponto seguinte).
## - BUG-017 (segunda parte): link suspenso por bloqueio que não é a porta travada volta com tempo que dobra a cada
##   nova suspensão.
## Passo de física de 1/60 s (--fixed-fps 60).

const Fx := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SECOND: int = 60
const GOAL: Vector3 = Vector3(0.0, 0.0, 8.0)
const STALL_EPSILON_M: float = 0.5


func _world(route: PackedVector3Array) -> Dictionary:
	var world: Node3D = add_isolated_world()
	Fx.navigation_floor(world, 40.0)
	Fx.add_route(world, &"observer", route)
	var enemy: EnemyController = Fx.spawn_observer(world, Vector3.ZERO)
	await wait_physics_frames(8)
	return {"world": world, "enemy": enemy}


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Anda até `goal` (raio 1 m) por no máximo `seconds`. Devolve chegada, tempo, maior altura e maior parada (s).
func _run_to(enemy: EnemyController, goal: Vector3, seconds: float) -> Dictionary:
	var anchor: Vector3 = enemy.global_position
	var still: int = 0
	var worst: int = 0
	var max_y: float = enemy.global_position.y
	for frame: int in range(int(seconds * SECOND)):
		await wait_physics_frames(1)
		var p: Vector3 = enemy.global_position
		max_y = maxf(max_y, p.y)
		if _flat(p, goal) <= 1.0:
			return {"arrived": true, "time_s": float(frame) / SECOND, "max_y": max_y, "worst_stall_s": float(worst) / SECOND}
		if _flat(p, anchor) > STALL_EPSILON_M:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
	return {"arrived": false, "time_s": seconds, "max_y": max_y, "worst_stall_s": float(worst) / SECOND}


func test_bug024_sobe_degrau_de_0_18_m_no_caminho() -> void:
	var parts: Dictionary = await _world(PackedVector3Array([GOAL]))
	var world: Node3D = parts["world"] as Node3D
	var enemy: EnemyController = parts["enemy"] as EnemyController
	# Plataforma de 0,18 m (o degrau da sandbox), 1 m de profundidade, larga demais para contornar.
	Fx.add_wall(world, Vector3(0.0, 0.09, 4.0), Vector3(6.0, 0.18, 1.0))
	await wait_physics_frames(2)
	var run: Dictionary = await _run_to(enemy, GOAL, 20.0)
	note("degrau de 0,18 m: %s" % str(run))
	assert_true(bool(run["arrived"]), "chega ao ponto do outro lado do degrau")
	assert_true(float(run["max_y"]) >= 0.15, "subiu o degrau (altura máxima %.3f m)" % float(run["max_y"]))
	assert_true(float(run["worst_stall_s"]) < 1.0, "sem parada no degrau (%.2f s)" % float(run["worst_stall_s"]))


func test_bug024_nao_sobe_degrau_mais_alto_que_0_3_m_e_contorna() -> void:
	var parts: Dictionary = await _world(PackedVector3Array([GOAL]))
	var world: Node3D = parts["world"] as Node3D
	var enemy: EnemyController = parts["enemy"] as EnemyController
	Fx.add_wall(world, Vector3(0.0, 0.2, 4.0), Vector3(1.0, 0.4, 0.5))
	await wait_physics_frames(2)
	var run: Dictionary = await _run_to(enemy, GOAL, 25.0)
	note("bloco estático de 0,4 m: %s" % str(run))
	assert_true(float(run["max_y"]) < 0.05, "não sobe 0,4 m (altura máxima %.3f m)" % float(run["max_y"]))
	assert_true(bool(run["arrived"]), "contorna e chega ao ponto")
	assert_true(float(run["worst_stall_s"]) < 9.0, "maior parada abaixo de 9 s (%.2f s)" % float(run["worst_stall_s"]))


func test_bug024_nao_sobe_objeto_dinamico_baixo_e_contorna() -> void:
	var parts: Dictionary = await _world(PackedVector3Array([GOAL]))
	var world: Node3D = parts["world"] as Node3D
	var enemy: EnemyController = parts["enemy"] as EnemyController
	Mundo.add_box(world, Vector3(0.0, 0.09, 4.0), Vector3(1.0, 0.18, 0.5), Mundo.LAYER_WORLD_DYNAMIC)
	await wait_physics_frames(2)
	var run: Dictionary = await _run_to(enemy, GOAL, 25.0)
	note("objeto dinâmico de 0,18 m: %s" % str(run))
	assert_true(float(run["max_y"]) < 0.05, "objeto dinâmico não vira degrau (altura máxima %.3f m)" % float(run["max_y"]))
	assert_true(bool(run["arrived"]), "contorna e chega ao ponto")
	assert_true(float(run["worst_stall_s"]) < 9.0, "maior parada abaixo de 9 s (%.2f s)" % float(run["worst_stall_s"]))


func test_bug023_parede_que_fecha_o_caminho_faz_desistir_do_destino() -> void:
	# Parede dinâmica (fora da malha) de 30 m entre o Observer e o ponto 0; o ponto 1 fica do lado de cá.
	var side: Vector3 = Vector3(4.0, 0.0, -4.0)
	var parts: Dictionary = await _world(PackedVector3Array([GOAL, side]))
	var world: Node3D = parts["world"] as Node3D
	var enemy: EnemyController = parts["enemy"] as EnemyController
	Mundo.add_box(world, Vector3(0.0, 1.0, 4.0), Vector3(30.0, 2.0, 0.5), Mundo.LAYER_WORLD_DYNAMIC)
	await wait_physics_frames(2)
	var run: Dictionary = await _run_to(enemy, side, 40.0)
	note("parede que fecha o caminho do ponto 0: %s; estado %s" % [str(run), Mundo.state_name(enemy.get_state())])
	assert_true(bool(run["arrived"]), "desiste do ponto 0 e vai ao ponto 1")
	assert_true(float(run["worst_stall_s"]) < 9.0, "maior parada abaixo de 9 s (%.2f s)" % float(run["worst_stall_s"]))


func test_bug017_link_suspenso_por_obstaculo_no_vao_volta_com_tempo_dobrado() -> void:
	# Sandbox: bloco no vão de door_hall_quintal, do lado do hall, fora do arco do painel. A porta abre (não trava),
	# mas o vão está fechado: o Observer desiste e suspende o link. Cada nova suspensão dura o dobro da anterior.
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(12)
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var link: NavigationLink3D = root.find_child("NavLink_door_hall_quintal", true, false) as NavigationLink3D
	player.teleport_to(Vector3(9.0, 0.0, -4.5))
	var blocker: StaticBody3D = StaticBody3D.new()
	blocker.collision_layer = Mundo.LAYER_WORLD_DYNAMIC
	blocker.collision_mask = 0
	blocker.position = Vector3(19.7, 0.4, -1.2)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.3, 0.8, 0.9)
	shape.shape = box
	blocker.add_child(shape)
	root.add_child(blocker)
	var periods: Array[float] = []
	var off_since: int = -1
	var passed: bool = false
	for frame: int in range(170 * SECOND):
		await wait_physics_frames(1)
		if observer.global_position.x < 19.0:
			passed = true
		if not link.enabled and off_since < 0:
			off_since = frame
		elif link.enabled and off_since >= 0:
			periods.append(float(frame - off_since) / SECOND)
			off_since = -1
	note("bloco no vão: períodos com o link desligado %s; desligado no fim: %s; passou ao hall: %s" % [
		str(periods), str(off_since >= 0), str(passed)])
	assert_false(passed, "com o vão fechado, o Observer não passa ao hall")
	assert_true(periods.size() >= 2, "o link é suspenso e religado mais de uma vez (%d)" % periods.size())
	if periods.size() >= 2:
		assert_true(absf(periods[0] - EnemyController.LINK_SUSPEND_S) <= 0.5,
			"a primeira suspensão dura LINK_SUSPEND_S (%.2f s)" % periods[0])
		assert_true(absf(periods[1] - 2.0 * EnemyController.LINK_SUSPEND_S) <= 0.5,
			"a segunda dura o dobro (%.2f s)" % periods[1])
	await release_and_flush(root)
