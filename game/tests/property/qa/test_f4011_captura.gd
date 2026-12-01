extends TestCase
## F4-011 (QA Engineer): tentativas de quebrar a captura (D4-04, AI-07, ENM-INV-1) na sandbox_ia real. Cenários: captura
## só em CHASE e uma vez só; captura durante a pausa (sem captura com o jogo pausado); pausa durante a contagem da tela de
## captura (documenta BUG-021); capturado enquanto segura um objeto (a mão trava e o arremesso é ignorado). O reinício é
## substituído por um contador (restart_callable), para não recarregar a cena do teste. Testes que documentam um defeito
## passam enquanto ele existir e registram o comportamento real (convenção do F3-011).

const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
## 1,4 m à frente do Observer, dentro do quintal (a porta quintal-hall, fechada, fica a 3 m e bloqueia a visão a mais distância).
const FRONT_DISTANCE_M: float = 1.4
const CHASE_MAX_FRAMES: int = 600
const RESTART_MAX_FRAMES: int = 240
const SECOND_FRAMES: int = 60


func _load_level() -> Dictionary:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	var restarts: Array = [0]
	screen.restart_callable = func() -> void: restarts[0] = int(restarts[0]) + 1
	await wait_physics_frames(SETTLE_FRAMES)
	return {"root": root, "screen": screen, "restarts": restarts}


func _in_front(observer: EnemyController, distance: float) -> Vector3:
	var forward: Vector3 = -observer.global_transform.basis.z
	forward.y = 0.0
	return observer.global_position + forward.normalized() * distance


func test_c1_captura_so_em_chase_e_uma_vez_so() -> void:
	var setup: Dictionary = await _load_level()
	var root: Node = setup["root"] as Node
	var screen: CaptureScreen = setup["screen"] as CaptureScreen
	var restarts: Array = setup["restarts"] as Array
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var captures: Array = []
	var on_capture: Callable = func(enemy_id: StringName) -> void: captures.append(enemy_id)
	EventBus.player_captured.connect(on_capture)
	player.teleport_to(_in_front(observer, FRONT_DISTANCE_M))
	var state_at_capture: int = -1
	var frames: int = 0
	while captures.is_empty() and frames < CHASE_MAX_FRAMES:
		await wait_physics_frames(1)
		frames += 1
	if not captures.is_empty():
		state_at_capture = observer.get_state()
	# Mantém o jogador encostado no Observer por 4 s: nenhuma captura nova (trava) e nenhum reinício extra.
	for _extra: int in range(4 * SECOND_FRAMES):
		await wait_physics_frames(1)
	var waited: int = 0
	while int(restarts[0]) == 0 and waited < RESTART_MAX_FRAMES:
		await wait_physics_frames(1)
		waited += 1
	EventBus.player_captured.disconnect(on_capture)
	note("captura em %d quadros; estado no quadro da captura: %s; capturas %d; reinícios %d" % [
		frames, Mundo.state_name(state_at_capture), captures.size(), int(restarts[0])])
	assert_eq(captures.size(), 1, "uma captura, mesmo com o jogador encostado por mais 4 s")
	assert_eq(state_at_capture, Enums.EnemyState.CHASE, "a captura só acontece em CHASE")
	assert_true(screen.is_capturing(), "a tela de captura aparece")
	assert_true(player.is_input_locked(), "a entrada do jogador trava")
	assert_eq(int(restarts[0]), 1, "o reinício acontece uma vez")
	await release_and_flush(root)


func test_c2_nao_ha_captura_com_o_jogo_pausado() -> void:
	var setup: Dictionary = await _load_level()
	var root: Node = setup["root"] as Node
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var captures: Array = []
	var on_capture: Callable = func(enemy_id: StringName) -> void: captures.append(enemy_id)
	EventBus.player_captured.connect(on_capture)
	player.teleport_to(_in_front(observer, FRONT_DISTANCE_M))
	# Pausa no próprio sinal de CHASE: é emitido no tick de IA (−40), antes da área de captura (−30) do mesmo quadro. Sem isso
	# a captura acontece no quadro da mudança e a pausa chega tarde demais.
	var paused_in_chase: Array = [false]
	var pause_on_chase: Callable = func(_old: Enums.EnemyState, new_state: Enums.EnemyState) -> void:
		if new_state == Enums.EnemyState.CHASE and not bool(paused_in_chase[0]):
			paused_in_chase[0] = true
			get_tree().paused = true
	observer.state_changed.connect(pause_on_chase)
	var chase_frames: int = 0
	while not bool(paused_in_chase[0]) and chase_frames < CHASE_MAX_FRAMES:
		await wait_physics_frames(1)
		chase_frames += 1
	observer.state_changed.disconnect(pause_on_chase)
	var captures_at_pause: int = captures.size()
	var paused_state: int = observer.get_state()
	# Encosta o jogador no Observer com o jogo pausado: o corpo e a área de captura não evoluem.
	player.global_position = observer.global_position
	await wait_physics_frames(3 * SECOND_FRAMES)
	var during_pause: int = captures.size() - captures_at_pause
	get_tree().paused = false
	await wait_physics_frames(SECOND_FRAMES)
	var after_pause: int = captures.size() - captures_at_pause
	EventBus.player_captured.disconnect(on_capture)
	note("CHASE em %d quadros (estado %s ao pausar); capturas antes da pausa: %d; com o jogo pausado: %d; depois de despausar: %d" % [
		chase_frames, Mundo.state_name(paused_state), captures_at_pause, during_pause, after_pause])
	assert_eq(paused_state, Enums.EnemyState.CHASE, "pré-condição: o Observer estava em CHASE ao pausar")
	assert_eq(captures_at_pause, 0, "pré-condição: nenhuma captura antes da pausa")
	assert_eq(during_pause, 0, "com o jogo pausado não há captura")
	assert_eq(after_pause, 1, "ao despausar, a captura acontece uma vez")
	await release_and_flush(root)


func test_c3_pausa_durante_a_contagem_da_captura_documenta_bug() -> void:
	# Documenta BUG-021. A tela de captura roda em PROCESS_MODE_ALWAYS, e o menu de pausa abre com a tecla pause mesmo com a
	# entrada travada. Se o jogador pausa nos 2,5 s da contagem, o reinício acontece com o jogo pausado. O esperado: a
	# contagem para enquanto o jogo está pausado, e o reinício só acontece depois de despausar.
	var setup: Dictionary = await _load_level()
	var root: Node = setup["root"] as Node
	var screen: CaptureScreen = setup["screen"] as CaptureScreen
	var restarts: Array = setup["restarts"] as Array
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var pause_menu: PauseMenu = root.find_child("PauseMenu", true, false) as PauseMenu
	player.teleport_to(_in_front(observer, FRONT_DISTANCE_M))
	var frames: int = 0
	while not screen.is_capturing() and frames < CHASE_MAX_FRAMES:
		await wait_physics_frames(1)
		frames += 1
	pause_menu.open_menu()
	var restarts_while_paused: int = -1
	var frames_paused: int = 0
	for _tick: int in range(3 * SECOND_FRAMES):
		await wait_physics_frames(1)
		frames_paused += 1
		if get_tree().paused and int(restarts[0]) > 0 and restarts_while_paused < 0:
			restarts_while_paused = frames_paused
	var restarts_in_pause: int = int(restarts[0])
	pause_menu.continue_game()
	note("tela de captura: pausa aberta com a contagem em curso; reinícios durante a pausa de 3 s: %d (primeiro reinício no quadro %d da pausa); menu aberto: %s" % [
		restarts_in_pause, restarts_while_paused, str(pause_menu.visible)])
	assert_true(screen.is_capturing(), "pré-condição: a captura estava em curso")
	# Director, depois da correção do BUG-021: a tela de captura é pausável; nada reinicia durante a pausa.
	assert_eq(restarts_in_pause, 0, "BUG-021 corrigido: nenhum reinício com o jogo pausado")
	assert_false(get_tree().paused, "o teste devolve o jogo despausado")
	await release_and_flush(root)


func test_c4_capturado_segurando_um_objeto_nao_arremessa_e_mantem_a_mao() -> void:
	var setup: Dictionary = await _load_level()
	var root: Node = setup["root"] as Node
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var throwables: Array = root.find_children("*", "Throwable", true, false)
	assert_true(throwables.size() > 0, "pré-condição: a sandbox tem objetos arremessáveis")
	if throwables.is_empty() or player == null:
		await release_and_flush(root)
		return
	var item: Throwable = throwables[0] as Throwable
	player.teleport_to(item.global_position + Vector3(0.0, 0.0, 0.8))
	await wait_physics_frames(SECOND_FRAMES)
	var picked: bool = player.get_hold().try_pick(item)
	await wait_physics_frames(2)
	assert_true(picked and player.get_hold().is_holding(), "pré-condição: o jogador segura um objeto")
	var captures: Array = []
	var on_capture: Callable = func(enemy_id: StringName) -> void: captures.append(enemy_id)
	EventBus.player_captured.connect(on_capture)
	player.teleport_to(_in_front(observer, FRONT_DISTANCE_M))
	var frames: int = 0
	while captures.is_empty() and frames < CHASE_MAX_FRAMES:
		await wait_physics_frames(1)
		frames += 1
	var throw_event: InputEventAction = InputEventAction.new()
	throw_event.action = InputBindings.THROW_ACTION
	throw_event.pressed = true
	player.call("_unhandled_input", throw_event)
	await wait_physics_frames(SECOND_FRAMES)
	EventBus.player_captured.disconnect(on_capture)
	note("capturado segurando um objeto no quadro %d; locked=%s; ainda segura após 'throw': %s" % [
		frames, str(player.is_input_locked()), str(player.get_hold().is_holding())])
	assert_eq(captures.size(), 1, "a captura aconteceu enquanto o jogador segurava o objeto")
	assert_true(player.is_input_locked(), "a entrada trava na captura")
	assert_true(player.get_hold().is_holding(), "o arremesso é ignorado na captura: o objeto continua na mão")
	await release_and_flush(root)
