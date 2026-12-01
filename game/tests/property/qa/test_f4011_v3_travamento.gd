extends TestCase
## F4-011 v3 (QA Engineer), verificação independente das correções D4-11 do Director na sandbox_ia.tscn real.
## - BUG-024 (corrigido pelo Director?): o Observer cruza a quina do Degrau_01 (topo a 0,18 m) nos dois sentidos, sobe e
##   desce; cenários determinísticos (patrulha) e com impacto emitido antes de o Observer sair do canto;
## - BUG-023 (obstáculo no caminho): bloco no caminho do quintal e do corredor, arremessado, mantido 10 s e removido;
## - BUG-017: objeto no arco de door_hall_quintal por 120 s e depois removido; três ciclos de arremessar e remover no arco;
##   asserções da expectativa da correção (D4-11 e v4 do Director);
## - custo por quadro: subida só com contato de parede, desvio só com travamento (contadores lidos com get());
## - BUG-025 (D4-12): impacto cuja estimativa caía fora da área andável: SEARCH direto, amostragem.
## Passo de física de 1/60 s (--fixed-fps 60).

const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const STALL_EPSILON_M: float = 0.5
const STALL_LIMIT_S: float = 9.0
## Degrau_01 (sandbox.tscn): caixa de 1,2 x 0,18 x 0,28 m, centro (17; 0,09; -1,14): x de 16,4 a 17,6; z de -1,28 a -1,00.
const STEP_X_MIN: float = 16.4
const STEP_X_MAX: float = 17.6
const STEP_TOP_M: float = 0.18
const FLOOR_Y_M: float = 0.05
const SPOT_COZINHA: Vector3 = Vector3(9.0, 0.0, -4.5)
const CORNER_EAST: Vector3 = Vector3(17.9, 0.0, -0.95)
## Alvo do outro lado do Degrau_01 (piso do lado leste, x > 17,6); a chegada a 0,4 m não encerra em cima do degrau.
const EAST_PAST_STEP: Vector3 = Vector3(18.8, 0.0, -0.9)
const HALL_WEST: Vector3 = Vector3(15.5, 0.0, -0.7)
const HALL_PATROL_01: Vector3 = Vector3(16.0, 0.0, -0.5)
const CORRIDOR_WEST: Vector3 = Vector3(10.0, 0.0, -0.7)
const OUTSIDE_WALL: Vector3 = Vector3(12.0, 0.0, -0.6)
const QUINTAL_START: Vector3 = Vector3(22.5, 0.0, -1.4)
const ROUTE_START: Vector3 = Vector3(23.0, 0.0, -1.0)
const DOOR_HALL_QUINTAL_CENTRE: Vector3 = Vector3(20.0, 0.0, -1.2)
const ARC_HALL_QUINTAL: Vector3 = Vector3(20.35, 0.1, -1.30)
const ARC_OBJECT_SIZE: Vector3 = Vector3(0.2, 0.2, 0.2)
const BOX_QUINTAL: Vector3 = Vector3(22.0, 0.4, -1.5)
const BOX_CORRIDOR: Vector3 = Vector3(13.0, 0.4, -0.7)
const BOX_SIZE: Vector3 = Vector3(0.5, 0.8, 0.5)
const HALL_X_LIMIT: float = 19.0
const CORRIDOR_X_LIMIT: float = 12.0
const LINK_MAX_TOGGLES_120S: int = 6
const LINK_MAX_ARC_ENTRIES_120S: int = 4
const AFTER_REMOVAL_S: float = 150.0
const AFTER_REMOVAL_SWEEP_S: float = 40.0
## Caracterização da varredura no arco: maior parada observada com o objeto (9,2 s) mais folga; ver BUG-017.
const ARC_SWEEP_STALL_CHARACTERIZED_S: float = 12.0
const IMPACT_TRIALS_PER_CASE: int = 6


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


## Contêiner Node3D para os blocos de teste (a raiz da sandbox_ia é um Node simples).
func _holder(root: Node) -> Node3D:
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	return holder


## Põe o Observer em `at` pelo reset_to (checkpoint de F5): cérebro novo, na posição dada.
func _spawn(observer: EnemyController, at: Vector3) -> void:
	var initial: EnemyInitialState = EnemyInitialState.new()
	initial.spawn_position = at
	observer.reset_to(initial)


## Emite um impacto de 75 dB (OBJECT_IMPACT) em `at`, como uma queda de objeto. Espera 1 quadro antes para o emissor
## entrar na árvore. Devolve o emissor (quem chama o libera).
func _impact(root: Node, at: Vector3, source_id: StringName) -> NoiseEmitter:
	var emitter: NoiseEmitter = NoiseEmitter.new()
	emitter.source_id = source_id
	emitter.position = at
	root.add_child(emitter)
	await wait_physics_frames(1)
	emitter.emit_noise(Enums.NoiseCategory.OBJECT_IMPACT, 75.0, 0.0, &"impact_test")
	return emitter


## Observa o Observer por até `frames` quadros; para ao chegar a `arrive_m` do destino. Registra: parada máxima (sem sair
## 0,5 m), altura máxima, se cruzou `x_limit` (para oeste ou para leste) e quando, se depois de cruzar esteve no piso, a
## altura final, e os estados vistos.
func _trace(observer: EnemyController, frames: int, goal: Vector3, arrive_m: float, x_limit: float, toward_west: bool) -> Dictionary:
	var anchor: Vector3 = observer.global_position
	var still: int = 0
	var worst: int = 0
	var max_y: float = observer.global_position.y
	var passed: bool = false
	var pass_frame: int = -1
	var floor_after_pass: bool = false
	var arrived: bool = false
	var states: Dictionary = {}
	for frame: int in range(frames):
		await wait_physics_frames(1)
		var p: Vector3 = observer.global_position
		var key: int = observer.get_state()
		states[key] = int(states.get(key, 0)) + 1
		max_y = maxf(max_y, p.y)
		var beyond: bool = (p.x < x_limit) if toward_west else (p.x > x_limit)
		if beyond and not passed:
			passed = true
			pass_frame = frame
		if passed and frame > pass_frame and p.y < FLOOR_Y_M:
			floor_after_pass = true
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
		"floor_after_pass": floor_after_pass, "worst_stall_s": float(worst) / SECOND, "max_y": max_y,
		"final_y": observer.global_position.y, "x_end": observer.global_position.x, "states": states,
		"final_state": Mundo.state_name(observer.get_state())}


## Um ciclo de varredura: Observer em `start`, obstáculo em `at` por 10 s (arremessado no caminho) e removido; depois, até
## `after_s` para seguir.
func _sweep_cycle(root: Node, observer: EnemyController, start: Vector3, at: Vector3, size: Vector3, goal: Vector3,
		arrive_m: float, x_limit: float, toward_west: bool, after_s: float) -> Dictionary:
	_spawn(observer, start)
	await wait_physics_frames(int(SECOND * 0.5))
	var box: StaticBody3D = Mundo.add_box(_holder(root), at, size, Mundo.LAYER_WORLD_DYNAMIC)
	await wait_physics_frames(2)
	var with_box: Dictionary = await _trace(observer, 10 * SECOND, goal, arrive_m, x_limit, toward_west)
	box.queue_free()
	# Sem o bloco, do mesmo ponto de partida (não do ponto onde ficou com o bloco): comparação justa.
	_spawn(observer, start)
	await wait_physics_frames(int(SECOND * 0.5))
	var after: Dictionary = await _trace(observer, int(after_s * SECOND), goal, arrive_m, x_limit, toward_west)
	return {"com": with_box, "sem": after}


## Uma tentativa de audição: Observer em `origin`, impacto em `impact`, 1,5 s de observação. Devolve o primeiro estado
## que não é PATROL, quantos quadros em INVESTIGATE e o destino de INVESTIGATE mais longe do impacto.
func _trial(root: Node, observer: EnemyController, origin: Vector3, impact: Vector3) -> Dictionary:
	_spawn(observer, origin)
	await wait_physics_frames(SECOND)
	var emitter: NoiseEmitter = await _impact(root, impact, &"objeto_teste")
	var first: String = "-"
	var investigate: int = 0
	var gap: float = 0.0
	for frame: int in range(int(SECOND * 1.5)):
		await wait_physics_frames(1)
		var key: int = observer.get_state()
		if key != Enums.EnemyState.PATROL and first == "-":
			first = Mundo.state_name(key)
		if key == Enums.EnemyState.INVESTIGATE:
			investigate += 1
			if observer.last_intent() != null:
				var target: Vector3 = observer.last_intent().move_target
				gap = maxf(gap, _flat(target, impact))
	emitter.queue_free()
	await wait_physics_frames(2)
	return {"first": first, "investigate": investigate, "gap": gap}


## Patrulha determinística: sem estímulo, o Observer cruza a quina do Degrau_01 seguindo a própria rota.
func _patrol_crossing(observer: EnemyController, start: Vector3, goal: Vector3, arrive_m: float,
		x_limit: float, toward_west: bool) -> Dictionary:
	_spawn(observer, start)
	await wait_physics_frames(2)
	return await _trace(observer, 40 * SECOND, goal, arrive_m, x_limit, toward_west)


func test_v3_bug024_patrulha_de_leste_cruza_a_quina_do_degrau_e_desce() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var run: Dictionary = await _patrol_crossing(observer, CORNER_EAST, CORRIDOR_WEST, 1.5, STEP_X_MIN, true)
	note("BUG-024 patrulha a partir do canto (leste): %s" % str(run))
	note("  estados: %s" % Mundo.describe_states(run["states"]))
	assert_true(bool(run["passed"]), "cruza a quina do Degrau_01 de leste para oeste (x < 16,4) em até 40 s")
	assert_true(float(run["worst_stall_s"]) < STALL_LIMIT_S,
		"maior parada abaixo de 9 s (%.2f s)" % float(run["worst_stall_s"]))
	assert_true(float(run["max_y"]) >= STEP_TOP_M - 0.03,
		"sobe o Degrau_01 (altura máxima %.3f m; topo %.2f m)" % [float(run["max_y"]), STEP_TOP_M])
	assert_true(bool(run["floor_after_pass"]), "desce ao piso depois de cruzar a quina (y < 0,05 m)")
	await release_and_flush(root)


func test_v3_bug024_patrulha_de_oeste_cruza_a_quina_do_degrau_e_desce() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	# Do hall, a rota vai à quina do lado leste; o caminho cruza o degrau de oeste para leste.
	var run: Dictionary = await _patrol_crossing(observer, HALL_WEST, EAST_PAST_STEP, 0.4, STEP_X_MAX, false)
	note("BUG-024 patrulha a partir do hall (oeste): %s" % str(run))
	note("  estados: %s" % Mundo.describe_states(run["states"]))
	assert_true(bool(run["passed"]), "cruza a quina do Degrau_01 de oeste para leste (x > 17,6) em até 40 s")
	assert_true(float(run["worst_stall_s"]) < STALL_LIMIT_S,
		"maior parada abaixo de 9 s (%.2f s)" % float(run["worst_stall_s"]))
	assert_true(float(run["max_y"]) >= STEP_TOP_M - 0.03,
		"sobe o Degrau_01 (altura máxima %.3f m; topo %.2f m)" % [float(run["max_y"]), STEP_TOP_M])
	assert_true(bool(run["floor_after_pass"]), "desce ao piso depois de cruzar a quina (y < 0,05 m)")
	await release_and_flush(root)


## BUG-024 pela condição do playtest: o Observer parado no canto recebe um impacto ANTES de sair (2 quadros depois do
## surgimento). O critério é o do defeito: não fica preso no degrau (parada menor que 9 s), independente de a pista ser
## investigada ou de a estimativa cair fora da área andável (BUG-025).
func test_v3_bug024_impacto_antes_de_sair_do_canto_nao_prende_o_observer() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	_spawn(observer, CORNER_EAST)
	await wait_physics_frames(2)
	var emitter: NoiseEmitter = await _impact(root, CORRIDOR_WEST, &"objeto_teste")
	var run: Dictionary = await _trace(observer, 40 * SECOND, CORRIDOR_WEST, 1.5, STEP_X_MIN, true)
	note("BUG-024 impacto no corredor, Observer no canto: %s" % str(run))
	note("  estados: %s" % Mundo.describe_states(run["states"]))
	assert_true(float(run["worst_stall_s"]) < STALL_LIMIT_S,
		"com o impacto antes de sair do canto, maior parada abaixo de 9 s (%.2f s)" % float(run["worst_stall_s"]))
	emitter.queue_free()
	await release_and_flush(root)


func test_v3_varredura_bloco_no_quintal_arremessado_mantido_e_removido() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var cycle: Dictionary = await _sweep_cycle(root, observer, ROUTE_START, BOX_QUINTAL, BOX_SIZE, HALL_PATROL_01, 1.5,
		HALL_X_LIMIT, true, AFTER_REMOVAL_SWEEP_S)
	var with_box: Dictionary = cycle["com"]
	var after: Dictionary = cycle["sem"]
	note("BUG-023 bloco no caminho do quintal, por 10 s: %s" % str(with_box))
	note("BUG-023 mesmo ciclo, depois de removido: %s" % str(after))
	assert_true(float(with_box["worst_stall_s"]) < STALL_LIMIT_S,
		"com o bloco no caminho, maior parada abaixo de 9 s (%.2f s)" % float(with_box["worst_stall_s"]))
	assert_true(bool(after["passed"]), "depois de removido, o Observer passa ao hall em até %d s" % int(AFTER_REMOVAL_SWEEP_S))
	await release_and_flush(root)


func test_v3_varredura_bloco_no_corredor_arremessado_mantido_e_removido() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var cycle: Dictionary = await _sweep_cycle(root, observer, HALL_WEST, BOX_CORRIDOR, BOX_SIZE, CORRIDOR_WEST, 1.5,
		CORRIDOR_X_LIMIT, true, AFTER_REMOVAL_SWEEP_S)
	var with_box: Dictionary = cycle["com"]
	var after: Dictionary = cycle["sem"]
	note("BUG-023 bloco no corredor, por 10 s: %s" % str(with_box))
	note("BUG-023 mesmo ciclo, depois de removido: %s" % str(after))
	assert_true(float(with_box["worst_stall_s"]) < STALL_LIMIT_S,
		"com o bloco no corredor, maior parada abaixo de 9 s (%.2f s)" % float(with_box["worst_stall_s"]))
	assert_true(bool(after["passed"]) or bool(after["arrived"]),
		"depois de removido, o Observer segue pelo corredor em até %d s" % int(AFTER_REMOVAL_SWEEP_S))
	await release_and_flush(root)


## BUG-017, reprodução da v2: objeto de 0,2 m no arco de door_hall_quintal por 120 s (confinamento do Observer no quintal),
## depois removido com o Observer dentro do giro do painel. Expectativa da correção (D4-11 e correção v3): sem o objeto, o
## Observer passa ao hall, sem parada longa, e a porta responde ao jogador.
func test_v3_bug017_arco_de_hall_quintal_120_s_e_remocao() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var link: NavigationLink3D = root.find_child("NavLink_door_hall_quintal", true, false) as NavigationLink3D
	player.teleport_to(SPOT_COZINHA)
	var arc: StaticBody3D = Mundo.add_box(_holder(root), ARC_HALL_QUINTAL, ARC_OBJECT_SIZE, Mundo.LAYER_WORLD_DYNAMIC)
	await wait_physics_frames(2)
	var toggles: int = 0
	var entries: int = 0
	var was_near: bool = false
	var last_enabled: bool = link.enabled
	var off_frame: int = -1
	var periods: Array[float] = []
	var anchor: Vector3 = observer.global_position
	var still: int = 0
	var worst: int = 0
	var passed_while_blocked: bool = false
	for frame: int in range(120 * SECOND):
		await wait_physics_frames(1)
		if link.enabled != last_enabled:
			toggles += 1
			last_enabled = link.enabled
			if not link.enabled:
				off_frame = frame
			elif off_frame >= 0:
				periods.append(float(frame - off_frame) / SECOND)
				off_frame = -1
		var p: Vector3 = observer.global_position
		if p.x < HALL_X_LIMIT:
			passed_while_blocked = true
		var near: bool = _flat(p, DOOR_HALL_QUINTAL_CENTRE) < 2.5
		if near and not was_near:
			entries += 1
		was_near = near
		if _flat(p, anchor) > STALL_EPSILON_M:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
	var worst_s: float = float(worst) / SECOND
	var link_off_at_end: bool = not link.enabled
	note("BUG-017 arco de door_hall_quintal, 120 s: trocas do link %d; entradas no arco (2,5 m) %d; períodos desligado %s s; link desligado no fim %s; maior parada %.2f s; passou ao hall enquanto bloqueado: %s; estado %s" % [
		toggles, entries, str(periods), str(link_off_at_end), worst_s, str(passed_while_blocked),
		Mundo.state_name(observer.get_state())])
	assert_true(toggles <= LINK_MAX_TOGGLES_120S, "link trocado no máximo %d vezes em 120 s (%d)" % [LINK_MAX_TOGGLES_120S, toggles])
	assert_true(entries <= LINK_MAX_ARC_ENTRIES_120S, "entradas no arco até %d em 120 s (%d)" % [LINK_MAX_ARC_ENTRIES_120S, entries])
	# Director (D4-11 e correção v3 do BUG-017): com o objeto no arco, o link fica desligado e o Observer fica no quintal,
	# no ponto 00 (único alcançável: D4-09). A parada longa dessa fase é esse confinamento, não mais o defeito.
	assert_false(passed_while_blocked, "com o objeto no arco, o Observer não passa ao hall")
	assert_true(link_off_at_end, "com a porta travada pelo objeto, o link do arco continua desligado")
	arc.queue_free()
	await wait_physics_frames(2)
	var after: Dictionary = await _trace(observer, int(AFTER_REMOVAL_S * SECOND), HALL_PATROL_01, 1.5, HALL_X_LIMIT, true)
	note("BUG-017 depois de removido o objeto: %s" % str(after))
	# Director (correção v3): travada pelo próprio Observer, a porta não segura o link; ele anda e o painel termina.
	assert_true(bool(after["passed"]),
		"BUG-017 corrigido: retirado o objeto, o Observer passa ao hall (em %.1f s)" % float(after["pass_s"]))
	assert_true(float(after["worst_stall_s"]) < STALL_LIMIT_S,
		"BUG-017 corrigido: depois de retirado o objeto, parada máxima abaixo de 9 s (%.1f s)" % float(after["worst_stall_s"]))
	# Consequência para o jogador: com a porta em movimento e travada, interact() é ignorado (door.gd: "if _moving: return").
	var door: Door = root.find_child("door_hall_quintal", true, false) as Door
	var state_before: int = int(door.get_state())
	var context: InteractionContext = InteractionContext.new()
	context.actor = player
	context.held = false
	door.interact(context)
	await wait_physics_frames(SECOND)
	note("BUG-017 porta depois de 150 s: estado %d antes e %d depois de interagir; em movimento %s; travada %s; Observer em %s" % [
		state_before, int(door.get_state()), str(door.is_moving()), str(door.is_blocked()), str(observer.global_position)])
	assert_true(not door.is_blocked() and int(door.get_state()) != state_before,
		"BUG-017 corrigido: a porta não fica travada e responde à interação do jogador")
	await release_and_flush(root)


## Varredura repetida no arco: três ciclos de arremessar (10 s), remover e seguir, a partir do quintal. Caracteriza o
## observado: cada ciclo volta a passar depois de removido; a parada com o objeto no arco é limítrofe (BUG-017).
func test_v3_varredura_arco_tres_vezes_arremessar_e_remover() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var worst_with: Array[float] = []
	var passed_after: Array[bool] = []
	for cycle_index: int in range(3):
		var cycle: Dictionary = await _sweep_cycle(root, observer, QUINTAL_START, ARC_HALL_QUINTAL, ARC_OBJECT_SIZE,
			HALL_PATROL_01, 1.5, HALL_X_LIMIT, true, AFTER_REMOVAL_S)
		var with_box: Dictionary = cycle["com"]
		var after: Dictionary = cycle["sem"]
		worst_with.append(float(with_box["worst_stall_s"]))
		passed_after.append(bool(after["passed"]))
		note("varredura do arco, ciclo %d: com o objeto (parada %.2f s, estado %s); depois de removido (passou %s em %.2f s, estado %s)" % [
			cycle_index + 1, float(with_box["worst_stall_s"]), str(with_box["final_state"]), str(after["passed"]),
			float(after["pass_s"]), str(after["final_state"])])
	for index: int in range(3):
		assert_true(worst_with[index] < ARC_SWEEP_STALL_CHARACTERIZED_S,
			"ciclo %d: com o objeto no arco, parada de %.2f s (caracterização: limítrofe ao critério de 9 s; BUG-017)" % [
				index + 1, worst_with[index]])
		assert_true(passed_after[index], "ciclo %d: depois de removido, passa ao hall em até %d s" % [index + 1, int(AFTER_REMOVAL_S)])
	await release_and_flush(root)


## Custo por quadro, na patrulha livre: os contadores de desvio não se movem; a subida só é tentada em contato de parede
## (is_on_wall, DOIS quadros de gate no controlador). Os contadores são lidos com get() (privados, só leitura).
func test_v3_custo_por_quadro_patrulha_livre_sem_desvio_e_subida_so_com_parede() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	_spawn(observer, ROUTE_START)
	await wait_physics_frames(2)
	var frames: int = 40 * SECOND
	var wall_frames: int = 0
	var detour_frames: int = 0
	var stuck_frames: int = 0
	var max_detours: int = 0
	var max_stuck_s: float = 0.0
	for _frame: int in range(frames):
		await wait_physics_frames(1)
		if observer.is_on_wall():
			wall_frames += 1
		if bool(observer.get("_detour_active")):
			detour_frames += 1
		var stuck_s: float = float(observer.get("_stuck_s"))
		if stuck_s > 0.0:
			stuck_frames += 1
		max_stuck_s = maxf(max_stuck_s, stuck_s)
		max_detours = maxi(max_detours, int(observer.get("_detours")))
	note("custo, patrulha livre de 40 s: quadros com contato de parede (única situação em que a subida é tentada) %d de %d; quadros em desvio %d; quadros com contagem de travamento > 0 %d (maior %.2f s, limite 2,0 s); maior nº de desvios %d" % [
		wall_frames, frames, detour_frames, stuck_frames, max_stuck_s, max_detours])
	assert_eq(detour_frames, 0, "patrulha livre: nenhum quadro em desvio (só com travamento)")
	assert_eq(max_detours, 0, "patrulha livre: nenhum desvio iniciado")
	await release_and_flush(root)


## BUG-025 (D4-12): impacto ouvido pela passagem entre salas. Antes da correção, a estimativa caía fora da área andável e o
## Observer ia direto a SEARCH. Amostragem: 4 combinações de origem e impacto, 6 tentativas cada, mesma sala e sequência de
## eventos (o RNG é semeado pela cena, então o resultado é repetível). Expectativa da correção: nenhum SEARCH direto.
func test_v3_bug025_impactos_atras_de_passagem_levam_a_investigacao() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var origins: Array[Vector3] = [HALL_WEST, CORNER_EAST]
	var impacts: Array[Vector3] = [CORRIDOR_WEST, OUTSIDE_WALL]
	var total: int = 0
	var direct_search: int = 0
	var investigated: int = 0
	var worst_gap: float = 0.0
	for origin: Vector3 in origins:
		for impact: Vector3 in impacts:
			for _trial_index: int in range(IMPACT_TRIALS_PER_CASE):
				var result: Dictionary = await _trial(root, observer, origin, impact)
				total += 1
				if str(result["first"]) == "SEARCH":
					direct_search += 1
				if int(result["investigate"]) > 0:
					investigated += 1
				worst_gap = maxf(worst_gap, float(result["gap"]))
				note("BUG-025 origem %s, impacto %s: primeiro estado %s; quadros em INVESTIGATE %d; destino mais longe do impacto %.2f m" % [
					str(origin), str(impact), str(result["first"]), int(result["investigate"]), float(result["gap"])])
	note("BUG-025 resumo: %d de %d impactos foram direto a SEARCH; %d tiveram INVESTIGATE; destino de INVESTIGATE até %.2f m do impacto" % [
		direct_search, total, investigated, worst_gap])
	# Director, depois da correção do BUG-025 (D4-12): pista inalcançável vai ao ponto alcançável mais perto (até 2,5 m).
	assert_eq(direct_search, 0,
		"BUG-025 corrigido: nenhum impacto vai direto a SEARCH (%d de %d)" % [direct_search, total])
	assert_eq(investigated, total, "BUG-025 corrigido: todos os impactos levam a INVESTIGATE (%d de %d)" % [investigated, total])
	await release_and_flush(root)
