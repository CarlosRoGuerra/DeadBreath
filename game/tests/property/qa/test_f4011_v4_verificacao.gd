extends TestCase
## F4-011 v4 (QA Engineer), verificação independente das correções D4-11 e D4-12 do Director, na sandbox_ia.tscn real.
## - BUG-017 (confinamento): o Observer confinado no quintal, dentro do giro do painel de door_hall_quintal, quando o
##   objeto sai. Retirada aos 30 s e aos 60 s (a v3 cobre 120 s): o Observer deve passar ao hall, sem parada longa, e a
##   porta não deve ficar travada por ele;
## - BUG-017 (autotravamento): o jogador abre a porta com o Observer no giro; e o caso de perseguição com a porta aberta
##   (caracterização até a captura);
## - BUG-025 (D4-12): impactos atrás de outras passagens (sala-cozinha e sala-corredor): nenhum SEARCH direto, e o destino de
##   INVESTIGATE não muda a cada tick.
## Passo de física de 1/60 s (--fixed-fps 60). Asserções do comportamento esperado (a correção). Se falharem, o defeito reabre.

const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const STALL_EPSILON_M: float = 0.5
const STALL_LIMIT_S: float = 9.0
const SPOT_COZINHA: Vector3 = Vector3(9.0, 0.0, -4.5)
const QUINTAL_FAR: Vector3 = Vector3(22.5, 0.0, -1.4)
const ARC_HALL_QUINTAL: Vector3 = Vector3(20.35, 0.1, -1.30)
const ARC_OBJECT_SIZE: Vector3 = Vector3(0.2, 0.2, 0.2)
const DOOR_HINGE: Vector3 = Vector3(20.0, 0.0, -1.65)
const PANEL_LENGTH_M: float = 0.9
const BODY_RADIUS_M: float = 0.35
const HALL_PATROL_01: Vector3 = Vector3(16.0, 0.0, -0.5)
const HALL_X_LIMIT: float = 19.0
const AFTER_REMOVAL_S: float = 150.0
## Pontos de ronda da sandbox (PatrolPoint_03 sala, _04 cozinha, _05 sala, _02 corredor).
const SALA_POINT_03: Vector3 = Vector3(4.5, 0.0, -1.5)
const SALA_POINT_05: Vector3 = Vector3(4.5, 0.0, -4.5)
const COZINHA_POINT_04: Vector3 = Vector3(9.5, 0.0, -3.5)
const CORRIDOR_POINT_02: Vector3 = Vector3(10.0, 0.0, -0.7)
const TRIALS_PER_PAIR: int = 12
const TARGET_CHANGE_TOLERANCE_M: float = 0.05
const TARGET_CHANGES_LIMIT: int = 2


func _load_level() -> Node:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	return root


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _holder(root: Node) -> Node3D:
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	return holder


func _spawn(observer: EnemyController, at: Vector3) -> void:
	var initial: EnemyInitialState = EnemyInitialState.new()
	initial.spawn_position = at
	observer.reset_to(initial)


func _impact(root: Node, at: Vector3, source_id: StringName) -> NoiseEmitter:
	var emitter: NoiseEmitter = NoiseEmitter.new()
	emitter.source_id = source_id
	emitter.position = at
	root.add_child(emitter)
	await wait_physics_frames(1)
	emitter.emit_noise(Enums.NoiseCategory.OBJECT_IMPACT, 75.0, 0.0, &"impact_test")
	return emitter


func _blocker_name(door: Door) -> String:
	var hit: Node = door.get_blocker()
	return "-" if hit == null else str(hit.name)


## Observa até `frames` quadros; para ao chegar a `arrive_m` de `goal`. Parada máxima sem sair 0,5 m; se cruzou
## `x_limit` (para oeste, se `toward_west`) e quando; altura máxima; estado final.
func _trace(observer: EnemyController, frames: int, goal: Vector3, arrive_m: float, x_limit: float, toward_west: bool) -> Dictionary:
	var anchor: Vector3 = observer.global_position
	var still: int = 0
	var worst: int = 0
	var passed: bool = false
	var pass_frame: int = -1
	var arrived: bool = false
	var max_y: float = observer.global_position.y
	for frame: int in range(frames):
		await wait_physics_frames(1)
		var p: Vector3 = observer.global_position
		max_y = maxf(max_y, p.y)
		var beyond: bool = (p.x < x_limit) if toward_west else (p.x > x_limit)
		if beyond and not passed:
			passed = true
			pass_frame = frame
		if _flat(p, goal) <= arrive_m:
			arrived = true
			break
		if _flat(p, anchor) > STALL_EPSILON_M:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
	return {"arrived": arrived, "passed": passed, "pass_s": float(pass_frame) / SECOND,
		"worst_stall_s": float(worst) / SECOND, "max_y": max_y, "final_state": Mundo.state_name(observer.get_state())}


## BUG-017: Observer confinado no quintal com o objeto no arco; retirado aos `remove_at_s` s, com o Observer onde estiver.
func _confinement_case(remove_at_s: int) -> Dictionary:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var door: Door = root.find_child("door_hall_quintal", true, false) as Door
	player.teleport_to(SPOT_COZINHA)
	var arc: StaticBody3D = Mundo.add_box(_holder(root), ARC_HALL_QUINTAL, ARC_OBJECT_SIZE, Mundo.LAYER_WORLD_DYNAMIC)
	await wait_physics_frames(2)
	await wait_physics_frames(remove_at_s * SECOND)
	var hinge_m: float = _flat(observer.global_position, DOOR_HINGE)
	var blocker_with_object: String = _blocker_name(door)
	var state_at_removal: String = Mundo.state_name(observer.get_state())
	var position_at_removal: Vector3 = observer.global_position
	arc.queue_free()
	await wait_physics_frames(2)
	var blocker_after: String = _blocker_name(door)
	var after: Dictionary = await _trace(observer, int(AFTER_REMOVAL_S * SECOND), HALL_PATROL_01, 1.5, HALL_X_LIMIT, true)
	var door_blocked_end: bool = door.is_blocked()
	note("BUG-017 retirada aos %d s: Observer em %s (estado %s), a %.2f m da dobradiça (corpo %.2f m; giro %.2f m); bloqueador com o objeto: %s; bloqueador logo após a retirada: %s. Depois: %s; porta bloqueada no fim: %s" % [
		remove_at_s, str(position_at_removal), state_at_removal, hinge_m, hinge_m - BODY_RADIUS_M, PANEL_LENGTH_M,
		blocker_with_object, blocker_after, str(after), str(door_blocked_end)])
	await release_and_flush(root)
	return {"passed": after["passed"], "pass_s": after["pass_s"], "worst_s": after["worst_stall_s"],
		"door_blocked_end": door_blocked_end, "hinge_m": hinge_m, "blocker_with_object": blocker_with_object}


func test_v4_bug017_confinado_retirado_aos_30_s_passa_ao_hall() -> void:
	var result: Dictionary = await _confinement_case(30)
	assert_true(bool(result["passed"]), "retirado aos 30 s, o Observer passa ao hall em até 150 s (em %.1f s)" % float(result["pass_s"]))
	assert_true(float(result["worst_s"]) < STALL_LIMIT_S,
		"retirado aos 30 s, parada máxima abaixo de 9 s (%.2f s)" % float(result["worst_s"]))
	assert_false(bool(result["door_blocked_end"]), "retirado aos 30 s, a porta não fica travada no fim")


func test_v4_bug017_confinado_retirado_aos_60_s_passa_ao_hall() -> void:
	var result: Dictionary = await _confinement_case(60)
	assert_true(bool(result["passed"]), "retirado aos 60 s, o Observer passa ao hall em até 150 s (em %.1f s)" % float(result["pass_s"]))
	assert_true(float(result["worst_s"]) < STALL_LIMIT_S,
		"retirado aos 60 s, parada máxima abaixo de 9 s (%.2f s)" % float(result["worst_s"]))
	assert_false(bool(result["door_blocked_end"]), "retirado aos 60 s, a porta não fica travada no fim")


## BUG-017 (autotravamento): o jogador abre a porta pelo lado do hall com o Observer dentro do giro, no quintal, perto da
## dobradiça (cerca de 1,1 m do centro da dobradiça: o corpo alcança o painel). Antes da correção, o painel batia no Observer e a
## porta seguia travada por ele. Expectativa: o Observer passa ao hall e a porta não fica travada.
const OBSERVER_IN_SWING: Vector3 = Vector3(21.15, 0.0, -1.54)
const HALL_DOOR_SIDE: Vector3 = Vector3(18.8, 0.0, -1.2)


func test_v4_bug017_jogador_abre_a_porta_com_o_observer_no_giro() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var door: Door = root.find_child("door_hall_quintal", true, false) as Door
	var link: NavigationLink3D = root.find_child("NavLink_door_hall_quintal", true, false) as NavigationLink3D
	player.teleport_to(HALL_DOOR_SIDE)
	_spawn(observer, OBSERVER_IN_SWING)
	await wait_physics_frames(2)
	hinge_probe_before(observer)
	var context: InteractionContext = InteractionContext.new()
	context.actor = player
	context.held = false
	door.interact(context)
	# Sem linha de visão: o jogador sai da frente da porta aberta logo depois de abri-la. Assim a parada é do painel travado,
	# não da perseguição (CHASE) a um jogador visto através do vão.
	player.teleport_to(SPOT_COZINHA)
	await wait_physics_frames(int(SECOND * 0.5))
	var blocker_at_open: String = _blocker_name(door)
	var link_enabled_after_open: bool = link.enabled
	note("BUG-017 jogador abre a porta com o Observer no giro: bloqueador meio segundo depois: %s; link ligado: %s; Observer em %s, a %.2f m da dobradiça" % [
		blocker_at_open, str(link_enabled_after_open), str(observer.global_position), _flat(observer.global_position, DOOR_HINGE)])
	var run: Dictionary = await _trace(observer, 60 * SECOND, HALL_PATROL_01, 1.5, HALL_X_LIMIT, true)
	var door_blocked_end: bool = door.is_blocked()
	note("BUG-017 autotravamento, depois de 60 s: %s; porta bloqueada no fim: %s; link ligado no fim: %s" % [
		str(run), str(door_blocked_end), str(link.enabled)])
	assert_true(bool(run["passed"]), "porta aberta pelo jogador com o Observer no giro: o Observer passa ao hall em até 60 s")
	assert_true(float(run["worst_stall_s"]) < STALL_LIMIT_S,
		"porta aberta pelo jogador com o Observer no giro: parada máxima abaixo de 9 s (%.2f s)" % float(run["worst_stall_s"]))
	assert_false(door_blocked_end, "a porta não fica travada no fim")
	await release_and_flush(root)


## Caracterização (v4): o jogador abre a porta com o Observer no giro e continua visível do outro lado do vão. A trajetória é
## registrada a cada 2 s: o Observer sai do painel, alcança o jogador em CHASE e a captura acontece.
func test_v4_perseguicao_com_porta_aberta_sobre_o_observer_termina_em_captura() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var door: Door = root.find_child("door_hall_quintal", true, false) as Door
	player.teleport_to(HALL_DOOR_SIDE)
	_spawn(observer, OBSERVER_IN_SWING)
	await wait_physics_frames(2)
	var context: InteractionContext = InteractionContext.new()
	context.actor = player
	context.held = false
	door.interact(context)
	var samples: PackedStringArray = PackedStringArray()
	var captures: Array = []
	var on_captured: Callable = func(_enemy_id: StringName) -> void: captures.append(1)
	EventBus.player_captured.connect(on_captured)
	var passed_s: float = -1.0
	var worst: int = 0
	var still: int = 0
	var anchor: Vector3 = observer.global_position
	var chase_frames: int = 0
	for frame: int in range(90 * SECOND):
		await wait_physics_frames(1)
		var p: Vector3 = observer.global_position
		if observer.get_state() == Enums.EnemyState.CHASE:
			chase_frames += 1
		if _flat(p, anchor) > STALL_EPSILON_M:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
		if p.x < HALL_X_LIMIT and passed_s < 0.0:
			passed_s = float(frame) / SECOND
		if frame % (2 * SECOND) == 2 * SECOND - 1:
			var slide: String = "-"
			if observer.get_slide_collision_count() > 0:
				var collider: Node = observer.get_slide_collision(observer.get_slide_collision_count() - 1).get_collider() as Node
				slide = "?" if collider == null else str(collider.name)
			var intent: EnemyIntent = observer.last_intent()
			var goal: String = "-" if intent == null else "(%.2f,%.2f) v=%.2f" % [intent.move_target.x, intent.move_target.z, intent.move_speed]
			samples.append("t=%d s obs=(%.2f,%.2f) st=%s bloqueador=%s colisao=%s alvo_movimento=%s jogador=(%.2f,%.2f) capturas=%d" % [
				(frame + 1) / SECOND, p.x, p.z, Mundo.state_name(observer.get_state()), _blocker_name(door), slide, goal,
				player.global_position.x, player.global_position.z, captures.size()])
	for line: String in samples:
		note("CANDIDATO perseguição com porta aberta: %s" % line)
	note("CANDIDATO perseguição: parada máxima %.2f s; quadros em CHASE %d de %d; passou ao hall em %.1f s (-1 = não)" % [
		float(worst) / SECOND, chase_frames, 90 * SECOND, passed_s])
	EventBus.player_captured.disconnect(on_captured)
	# Observado: o Observer sai do painel, passa pela porta e alcança o jogador visto do outro lado (CHASE); a captura é o
	# desfecho. A parada longa depois da captura é o estado de captura (sem reinício no teste), não um travamento.
	assert_eq(captures.size(), 1, "observado: com o jogador visível pela porta aberta, o Observer alcança e captura (CHASE)")
	assert_true(samples.size() == 45, "amostras registradas a cada 2 s (%d)" % samples.size())
	await release_and_flush(root)


func hinge_probe_before(observer: EnemyController) -> void:
	note("BUG-017 antes de abrir: Observer em %s, a %.2f m da dobradiça (corpo %.2f m; giro %.2f m)" % [
		str(observer.global_position), _flat(observer.global_position, DOOR_HINGE), _flat(observer.global_position, DOOR_HINGE) - BODY_RADIUS_M, PANEL_LENGTH_M])


## Uma tentativa de audição com o destino de INVESTIGATE acompanhado a cada tick: primeiro estado que não é PATROL,
## quadros em INVESTIGATE, trocas do destino (mais de 5 cm) e o destino mais longe do impacto.
func _trial_tracked(root: Node, observer: EnemyController, origin: Vector3, impact: Vector3) -> Dictionary:
	_spawn(observer, origin)
	await wait_physics_frames(SECOND)
	var emitter: NoiseEmitter = await _impact(root, impact, &"objeto_teste")
	var first: String = "-"
	var investigate: int = 0
	var changes: int = 0
	var gap: float = 0.0
	var has_last: bool = false
	var last_target: Vector3 = Vector3.ZERO
	for frame: int in range(int(SECOND * 1.5)):
		await wait_physics_frames(1)
		var key: int = observer.get_state()
		if key != Enums.EnemyState.PATROL and first == "-":
			first = Mundo.state_name(key)
		if key == Enums.EnemyState.INVESTIGATE:
			investigate += 1
			var intent: EnemyIntent = observer.last_intent()
			if intent != null:
				var target: Vector3 = intent.move_target
				if has_last and _flat(target, last_target) > TARGET_CHANGE_TOLERANCE_M:
					changes += 1
				last_target = target
				has_last = true
				gap = maxf(gap, _flat(target, impact))
	emitter.queue_free()
	await wait_physics_frames(2)
	return {"first": first, "investigate": investigate, "changes": changes, "gap": gap}


func test_v4_bug017_confinado_retirado_aos_120_s_passa_ao_hall() -> void:
	var result: Dictionary = await _confinement_case(120)
	assert_true(bool(result["passed"]), "retirado aos 120 s, o Observer passa ao hall em até 150 s (em %.1f s)" % float(result["pass_s"]))
	assert_true(float(result["worst_s"]) < STALL_LIMIT_S,
		"retirado aos 120 s, parada máxima abaixo de 9 s (%.2f s)" % float(result["worst_s"]))
	assert_false(bool(result["door_blocked_end"]), "retirado aos 120 s, a porta não fica travada no fim")


func test_v4_bug025_outras_passagens_investigam_o_ponto_alcancavel() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	# Jogador longe de todas as origens (quintal, do outro lado da porta fechada). Antes, em SPOT_COZINHA, ele ficava a 1,1 m
	# do ponto de origem da cozinha e o Observer o via (CHASE no primeiro tick): artefato da montagem, não do jogo.
	player.teleport_to(QUINTAL_FAR)
	var pairs: Array = [
		[SALA_POINT_03, COZINHA_POINT_04],
		[COZINHA_POINT_04, SALA_POINT_05],
		[SALA_POINT_03, CORRIDOR_POINT_02],
	]
	var total: int = 0
	var direct_search: int = 0
	var investigated: int = 0
	var max_changes: int = 0
	var worst_gap: float = 0.0
	for pair: Array in pairs:
		var origin: Vector3 = pair[0] as Vector3
		var impact: Vector3 = pair[1] as Vector3
		for _trial_index: int in range(TRIALS_PER_PAIR):
			var result: Dictionary = await _trial_tracked(root, observer, origin, impact)
			total += 1
			if str(result["first"]) == "SEARCH":
				direct_search += 1
			if int(result["investigate"]) > 0:
				investigated += 1
			max_changes = maxi(max_changes, int(result["changes"]))
			worst_gap = maxf(worst_gap, float(result["gap"]))
			note("BUG-025 v4 origem %s, impacto %s: primeiro estado %s; quadros em INVESTIGATE %d; trocas de destino %d; destino mais longe do impacto %.2f m" % [
				str(origin), str(impact), str(result["first"]), int(result["investigate"]), int(result["changes"]), float(result["gap"])])
	note("BUG-025 v4 resumo: %d de %d impactos foram direto a SEARCH; %d tiveram INVESTIGATE; trocas de destino por tentativa até %d; destino até %.2f m do impacto" % [
		direct_search, total, investigated, max_changes, worst_gap])
	assert_eq(direct_search, 0, "BUG-025 corrigido em outras passagens: nenhum impacto vai direto a SEARCH (%d de %d)" % [direct_search, total])
	assert_eq(investigated, total, "BUG-025 corrigido em outras passagens: todos levam a INVESTIGATE (%d de %d)" % [investigated, total])
	assert_true(max_changes <= TARGET_CHANGES_LIMIT,
		"o destino de INVESTIGATE não muda a cada tick (até %d trocas numa tentativa de 1,5 s)" % max_changes)
	await release_and_flush(root)
