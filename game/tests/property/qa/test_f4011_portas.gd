extends TestCase
## F4-011 (QA Engineer): tentativas de quebrar as portas no caminho do Observer (D4-03), na sandbox_ia real. Cenários:
## porta trancada no caminho (não atravessa e não fica preso para sempre); porta fechada na cara (é aberta); trancar a
## porta enquanto o Observer se aproxima; objeto no arco do painel (trava o painel); jogador no arco (não é penetrado nem
## empurrado). O jogador fica na cozinha, fora de visão, salvo onde o cenário diz o contrário. Testes que documentam um
## defeito passam enquanto ele existir e registram o comportamento real (convenção do F3-011); ver BUG_REPORTS.md.

const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const QAFixture := preload("res://tests/integration/qa/fixtures/qa_fixture.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND_FRAMES: int = 60
const SPOT_COZINHA: Vector3 = Vector3(9.0, 0.0, -4.5)
const SALA_X_LIMIT: float = 5.3  ## a porta sala-corredor fica em x = 6; o painel e o vão estão até ~5,6
const CORREDOR_X_LIMIT: float = 13.2  ## a porta corredor-hall fica em x = 14 (painel até 14,03)
const STALL_EPSILON_M: float = 0.5
const STALL_LIMIT_FRAMES: int = 30 * SECOND_FRAMES
const DOOR_HALL_QUINTAL: StringName = &"door_hall_quintal"
const DOOR_CORREDOR_HALL: StringName = &"door_corredor_hall"
const DOOR_SALA_CORREDOR: StringName = &"door_sala_corredor"
## Pontos da rota que são alcançáveis sem a porta sala-corredor: 00 quintal, 01 hall, 02 e 06 corredor, 07 hall.
const REACHABLE_ROUTE: Array[Vector3] = [
	Vector3(21.0, 0.0, -2.0), Vector3(16.0, 0.0, -0.5), Vector3(10.0, 0.0, -0.7),
	Vector3(11.0, 0.0, -0.7), Vector3(15.0, 0.0, -0.5),
]
## Ponto do arco do painel de door_corredor_hall (dobradiça em (14; −1,15), painel de 0,9 m, abertura para o hall).
const ARC_POINT_45: Vector3 = Vector3(14.35, 0.0, -0.8)

var _actors: Dictionary = {}


func _load_level() -> Node:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	# Sem reinício real: a tela de captura não recarrega a cena de teste (reload_current_scene).
	var screen: CaptureScreen = root.get_node_or_null("CaptureScreen") as CaptureScreen
	if screen != null:
		screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	return root


func _door(root: Node, door_id: StringName) -> Door:
	return root.find_child(String(door_id), true, false) as Door


func _record_actor(actor: Node, door_id: StringName) -> void:
	if not _actors.has(door_id):
		_actors[door_id] = []
	(_actors[door_id] as Array).append(actor)


func _near_any(point: Vector3, points: Array[Vector3], radius: float) -> int:
	for index: int in range(points.size()):
		if Vector2(point.x - points[index].x, point.z - points[index].z).length() <= radius:
			return index
	return -1


func test_d1_porta_trancada_no_caminho_nao_e_atravessada_e_nao_prende_o_observer() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var sala_door: Door = _door(root, DOOR_SALA_CORREDOR)
	assert_not_null(observer, "pré-condição: o Observer existe")
	assert_not_null(sala_door, "pré-condição: a porta sala-corredor existe")
	if observer == null or sala_door == null or player == null:
		await release_and_flush(root)
		return
	player.teleport_to(SPOT_COZINHA)
	sala_door.lock()
	assert_eq(sala_door.get_state(), Door.State.LOCKED, "pré-condição: a porta sala-corredor foi trancada (estava fechada)")
	var entered_sala: bool = false
	var visited: Dictionary = {}
	var anchor: Vector3 = observer.global_position
	var still_frames: int = 0
	var worst_stall: int = 0
	var captures: Array = [0]
	var on_capture: Callable = func(_enemy_id: StringName) -> void: captures[0] = int(captures[0]) + 1
	EventBus.player_captured.connect(on_capture)
	for _frame: int in range(40 * SECOND_FRAMES):
		await wait_physics_frames(1)
		var position: Vector3 = observer.global_position
		if position.x < SALA_X_LIMIT:
			entered_sala = true
		var index: int = _near_any(position, REACHABLE_ROUTE, 1.2)
		if index >= 0:
			visited[index] = true
		if Vector2(position.x - anchor.x, position.z - anchor.z).length() > STALL_EPSILON_M:
			anchor = position
			still_frames = 0
		else:
			still_frames += 1
			worst_stall = maxi(worst_stall, still_frames)
	EventBus.player_captured.disconnect(on_capture)
	note("porta trancada: Observer em x < %.1f: %s; pontos da rota alcançáveis visitados: %d; maior parada %.1f s; capturas %d; estado final %s" % [
		SALA_X_LIMIT, str(entered_sala), visited.size(), float(worst_stall) / 60.0, int(captures[0]),
		Mundo.state_name(observer.get_state())])
	assert_false(entered_sala, "o Observer não atravessa a porta trancada (nunca entra na sala em 40 s)")
	assert_true(visited.size() >= 3, "o Observer continua patrulhando os pontos alcançáveis (visitou %d)" % visited.size())
	assert_true(worst_stall < STALL_LIMIT_FRAMES, "não fica parado por 30 s ou mais (maior parada %.1f s)" % (float(worst_stall) / 60.0))
	await release_and_flush(root)


func test_d2_porta_fechada_no_caminho_e_aberta_pelo_observer() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var hall_door: Door = _door(root, DOOR_HALL_QUINTAL)
	var corridor_door: Door = _door(root, DOOR_CORREDOR_HALL)
	if observer == null or player == null or hall_door == null or corridor_door == null:
		assert_true(false, "pré-condição: Observer, jogador e as portas da rota existem")
		await release_and_flush(root)
		return
	_actors = {}
	var on_hall: Callable = func(actor: Node) -> void: _record_actor(actor, DOOR_HALL_QUINTAL)
	var on_corridor: Callable = func(actor: Node) -> void: _record_actor(actor, DOOR_CORREDOR_HALL)
	hall_door.interacted.connect(on_hall)
	corridor_door.interacted.connect(on_corridor)
	player.teleport_to(SPOT_COZINHA)
	var reached_corridor: bool = false
	var seconds: float = 0.0
	for _frame: int in range(40 * SECOND_FRAMES):
		await wait_physics_frames(1)
		seconds += 1.0 / 60.0
		if observer.global_position.x < CORREDOR_X_LIMIT:
			reached_corridor = true
			break
	hall_door.interacted.disconnect(on_hall)
	corridor_door.interacted.disconnect(on_corridor)
	var hall_actors: Array = _actors.get(DOOR_HALL_QUINTAL, []) as Array
	var corridor_actors: Array = _actors.get(DOOR_CORREDOR_HALL, []) as Array
	note("porta fechada na rota: chegou ao corredor: %s em %.1f s; porta quintal-hall aberta pelo Observer: %s; porta hall-corredor: %s" % [
		str(reached_corridor), seconds, str(hall_actors.has(observer)), str(corridor_actors.has(observer))])
	assert_true(hall_actors.has(observer), "a porta fechada entre o quintal e o hall é aberta pelo Observer (ator = Observer)")
	assert_true(corridor_actors.has(observer), "a porta fechada entre o hall e o corredor é aberta pelo Observer")
	assert_true(reached_corridor, "depois de abrir as portas, o Observer chega ao corredor")
	assert_eq(corridor_door.get_state(), Door.State.OPEN, "a porta do corredor fica aberta depois que o Observer passa")
	await release_and_flush(root)


func test_d3_trancar_a_porta_enquanto_o_observer_se_aproxima_nao_o_deixa_passar() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var corridor_door: Door = _door(root, DOOR_CORREDOR_HALL)
	if observer == null or player == null or corridor_door == null:
		assert_true(false, "pré-condição: Observer, jogador e a porta existem")
		await release_and_flush(root)
		return
	player.teleport_to(SPOT_COZINHA)
	var locked_at: float = -1.0
	var passed: bool = false
	var anchor: Vector3 = observer.global_position
	var still_frames: int = 0
	var worst_stall: int = 0
	for frame: int in range(60 * SECOND_FRAMES):
		await wait_physics_frames(1)
		var position: Vector3 = observer.global_position
		if locked_at < 0.0 and position.x < 15.6 and corridor_door.get_state() == Door.State.CLOSED:
			corridor_door.lock()
			locked_at = float(frame) / 60.0
		if position.x < CORREDOR_X_LIMIT:
			passed = true
		if Vector2(position.x - anchor.x, position.z - anchor.z).length() > STALL_EPSILON_M:
			anchor = position
			still_frames = 0
		else:
			still_frames += 1
			worst_stall = maxi(worst_stall, still_frames)
	note("porta trancada ao se aproximar (t=%.2f s): Observer passou para o corredor: %s; maior parada %.1f s; estado final %s" % [
		locked_at, str(passed), float(worst_stall) / 60.0, Mundo.state_name(observer.get_state())])
	assert_true(locked_at >= 0.0, "pré-condição: a porta foi trancada antes de o Observer passar")
	assert_false(passed, "a porta trancada no último instante não é atravessada")
	assert_true(worst_stall < STALL_LIMIT_FRAMES, "o Observer não fica parado por 30 s ou mais (maior parada %.1f s)" % (float(worst_stall) / 60.0))
	await release_and_flush(root)


func test_d4_objeto_no_arco_do_painel_trava_a_porta_e_o_observer_fica_preso_documenta_bug() -> void:
	# Documenta BUG-017. Um objeto (camada 2) no arco de abertura de door_corredor_hall: o painel bloqueia (door.is_blocked),
	# o Observer recua e espera, e a porta não completa a abertura enquanto o objeto estiver lá. O esperado: o Observer
	# desiste dessa passagem em PATROL_LEG_TIMEOUT_S (30 s) e segue a rota. O observado (abaixo) é a parada até o fim da
	# janela. O teste afirma o defeito e registra a saída do objeto (recuperação) no fim.
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var corridor_door: Door = _door(root, DOOR_CORREDOR_HALL)
	if observer == null or player == null or corridor_door == null:
		assert_true(false, "pré-condição: Observer, jogador e a porta existem")
		await release_and_flush(root)
		return
	var blocker: StaticBody3D = StaticBody3D.new()
	blocker.collision_layer = 2
	blocker.collision_mask = 0
	blocker.position = Vector3(14.84, 0.1, -1.0)
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.2, 0.2, 0.2)
	shape_node.shape = box
	blocker.add_child(shape_node)
	root.add_child(blocker)
	player.teleport_to(SPOT_COZINHA)
	var blocked_frames: int = 0
	var passed: bool = false
	var anchor: Vector3 = observer.global_position
	var still_frames: int = 0
	var worst_stall: int = 0
	for _frame: int in range(90 * SECOND_FRAMES):
		await wait_physics_frames(1)
		var position: Vector3 = observer.global_position
		if corridor_door.is_blocked():
			blocked_frames += 1
		if position.x < CORREDOR_X_LIMIT:
			passed = true
		if Vector2(position.x - anchor.x, position.z - anchor.z).length() > STALL_EPSILON_M:
			anchor = position
			still_frames = 0
		else:
			still_frames += 1
			worst_stall = maxi(worst_stall, still_frames)
	note("objeto no arco (camada 2): porta bloqueada em %d quadros; Observer passou: %s; maior parada %.1f s; ângulo do painel %.1f°; estado %s" % [
		blocked_frames, str(passed), float(worst_stall) / 60.0, corridor_door.get_panel_angle_deg(),
		Mundo.state_name(observer.get_state())])
	# Recuperação: tirado o objeto, o painel completa a abertura e o Observer atravessa?
	blocker.queue_free()
	var recovered: bool = false
	for _frame: int in range(20 * SECOND_FRAMES):
		await wait_physics_frames(1)
		if observer.global_position.x < CORREDOR_X_LIMIT:
			recovered = true
			break
	note("objeto retirado: porta angulo %.1f°, Observer atravessa em até 20 s: %s" % [
		corridor_door.get_panel_angle_deg(), str(recovered)])
	assert_true(blocked_frames > 0, "pré-condição: o objeto bloqueou o painel")
	assert_false(passed, "o Observer não atravessa enquanto o objeto estiver no arco")
	# Director, depois da correção do BUG-017: a passagem desiste em PASSAGE_TIMEOUT_S (6 s) e o link é suspenso.
	assert_true(worst_stall < int((EnemyController.PASSAGE_TIMEOUT_S + 3.0) * 60.0),
		"BUG-017 corrigido: o Observer não fica parado no arco mais que ~9 s (%.1f s)" % (float(worst_stall) / 60.0))
	assert_true(recovered, "recuperação: retirado o objeto, o Observer atravessa a porta")
	await release_and_flush(root)


func test_d6_o_observer_se_desconfia_da_propria_porta_documenta_bug() -> void:
	# Documenta BUG-020. O Observer abre a porta quintal-hall (ruído de porta de 50 dB, fonte da porta, não a dele): o filtro
	# de própria fonte (owner_id) só vale para os sons do inimigo, então ele ouve a porta que acabou de abrir. O esperado:
	# o Observer não reage à própria ação (ou reage só ao que vem de fora). O observado: a suspeita sobe no quadro seguinte.
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var hall_door: Door = _door(root, DOOR_HALL_QUINTAL)
	if observer == null or player == null or hall_door == null:
		assert_true(false, "pré-condição: Observer, jogador e a porta existem")
		await release_and_flush(root)
		return
	player.teleport_to(SPOT_COZINHA)
	var flags: Dictionary = {"opened_frame": -1, "frame": 0}
	var on_opened: Callable = func(actor: Node) -> void:
		if actor == observer and int(flags["opened_frame"]) < 0:
			flags["opened_frame"] = int(flags["frame"])
	hall_door.interacted.connect(on_opened)
	var first_change_frame: int = -1
	var first_change_state: int = -1
	var voice_after_open: StringName = &""
	var previous: int = observer.get_state()
	var after_open: Dictionary = {}
	for frame: int in range(12 * SECOND_FRAMES):
		await wait_physics_frames(1)
		flags["frame"] = frame
		var state: int = observer.get_state()
		if int(flags["opened_frame"]) >= 0:
			after_open[state] = int(after_open.get(state, 0)) + 1
		if int(flags["opened_frame"]) >= 0 and first_change_frame < 0 and state != previous:
			first_change_frame = frame
			first_change_state = state
		if first_change_frame >= 0 and voice_after_open == &"" and observer.last_intent() != null:
			voice_after_open = observer.last_intent().voice_line
		previous = state
		if first_change_frame >= 0 and frame > first_change_frame + 4 * SECOND_FRAMES:
			break
	hall_door.interacted.disconnect(on_opened)
	var opened: int = int(flags["opened_frame"])
	var delay: float = float(first_change_frame - opened) / 60.0 if first_change_frame >= 0 and opened >= 0 else -1.0
	note("porta própria: aberta no quadro %d; primeira mudança de estado %s em +%.2f s; fala %s; estados nos 4 s seguintes: %s" % [
		opened, Mundo.state_name(first_change_state), delay, str(voice_after_open), Mundo.describe_states(after_open)])
	assert_true(opened >= 0, "pré-condição: o Observer abre a porta quintal-hall")
	assert_true(first_change_frame < 0 or delay > 0.0, "o cronômetro da reação é positivo")
	# Director, depois da correção do BUG-020: o ruído da porta que ele abriu é dele e o próprio sensor não o ouve.
	assert_true(first_change_frame < 0,
		"BUG-020 corrigido: abrir a própria porta não muda o estado (%s em +%.2f s; fala %s)" % [
			Mundo.state_name(first_change_state), delay, str(voice_after_open)])
	await release_and_flush(root)


func test_d5_jogador_no_arco_da_porta_nao_e_penetrado_nem_empurrado() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var corridor_door: Door = _door(root, DOOR_CORREDOR_HALL)
	if observer == null or player == null or corridor_door == null:
		assert_true(false, "pré-condição: Observer, jogador e a porta existem")
		await release_and_flush(root)
		return
	player.get_motor().set_scripted_input(MotorInput.new())
	player.teleport_to(ARC_POINT_45)
	var start: Vector3 = player.global_position
	var penetrated_frames: int = 0
	var flags: Dictionary = {"blocked_by_player": false, "opened_by_observer": false}
	var on_blocked: Callable = func(body: Node) -> void:
		if body == player:
			flags["blocked_by_player"] = true
	var on_opened: Callable = func(actor: Node) -> void:
		if actor == observer:
			flags["opened_by_observer"] = true
	var captures: Array = [0]
	var on_capture: Callable = func(_enemy_id: StringName) -> void: captures[0] = int(captures[0]) + 1
	EventBus.player_captured.connect(on_capture)
	corridor_door.blocked.connect(on_blocked)
	corridor_door.interacted.connect(on_opened)
	for _frame: int in range(20 * SECOND_FRAMES):
		await wait_physics_frames(1)
		if QAFixture.body_overlaps_world(player):
			penetrated_frames += 1
	corridor_door.blocked.disconnect(on_blocked)
	corridor_door.interacted.disconnect(on_opened)
	EventBus.player_captured.disconnect(on_capture)
	var moved: float = (player.global_position - start).length()
	note("jogador no arco (45°): penetração em %d quadros; deslocamento %.3f m; porta bloqueada pelo jogador: %s; porta aberta pelo Observer: %s; ângulo %.1f°; capturas %d; estado do Observer %s" % [
		penetrated_frames, moved, str(flags["blocked_by_player"]), str(flags["opened_by_observer"]),
		corridor_door.get_panel_angle_deg(), int(captures[0]), Mundo.state_name(observer.get_state())])
	assert_eq(penetrated_frames, 0, "o jogador não é penetrado pelo painel")
	assert_true(moved < 0.01, "o painel não empurra o jogador (deslocamento %.4f m)" % moved)
	await release_and_flush(root)
