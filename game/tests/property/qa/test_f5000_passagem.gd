extends TestCase
## F5-000 / D5-01 (QA Engineer): passagem real do Observer por um jogador parado no escuro, sobre a rota (corredor, (7,2; −0,7)),
## com a patrulha natural da sandbox_ia (sem reposicionar o Observer). Mede: se entra em CHASE, em quanto tempo, a distância
## mínima e a visibilidade máxima que o sensor do Observer viu. Três posturas. Não altera produção.

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const SPOT_CORRIDOR: Vector3 = Vector3(7.2, 0.0, -0.7)
const WINDOW_S: int = 40
const STANCE_FRAMES: int = 6


func _load_level() -> Node:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	return root


func _set_stance(player: PlayerRoot, wanted: Enums.Stance) -> void:
	for attempt: int in range(8):
		if player.get_motor().get_stance() == wanted:
			break
		var input: MotorInput = MotorInput.new()
		if wanted == Enums.Stance.CRAWL:
			input.crawl_pressed = true
		else:
			input.crouch_pressed = true
		player.get_motor().set_scripted_input(input)
		await wait_physics_frames(1)
		player.get_motor().set_scripted_input(MotorInput.new())
		await wait_physics_frames(STANCE_FRAMES)


func _passage(stance: Enums.Stance, label: String) -> Dictionary:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_CORRIDOR)
	player.get_motor().set_scripted_input(MotorInput.new())
	await _set_stance(player, stance)
	player.teleport_to(SPOT_CORRIDOR)
	var stance_now: int = int(player.get_motor().get_stance())
	var exposure: float = player.get_light_probe().get_exposure()
	var first_chase: float = -1.0
	var min_distance: float = INF
	var max_visibility: float = 0.0
	var first_seen: float = -1.0
	for frame: int in range(WINDOW_S * SECOND):
		await wait_physics_frames(1)
		var t: float = float(frame) / SECOND
		var distance: float = Vector2(observer.global_position.x - player.global_position.x,
			observer.global_position.z - player.global_position.z).length()
		min_distance = minf(min_distance, distance)
		var batch: PerceptBatch = observer.last_batch()
		if batch != null:
			for percept: VisualPercept in batch.visual:
				max_visibility = maxf(max_visibility, percept.visibility)
				if first_seen < 0.0 and percept.visibility > 0.0:
					first_seen = t
		if first_chase < 0.0 and observer.get_state() == Enums.EnemyState.CHASE:
			first_chase = t
	note("%s no escuro (exposição %.2f), corredor: CHASE %s (em %.2f s); primeira visão %.2f s; distância mínima %.2f m; visibilidade máxima %.4f; postura %d" % [
		label, exposure, str(first_chase >= 0.0), first_chase, first_seen, min_distance, max_visibility, stance_now])
	await release_and_flush(root)
	return {"chase": first_chase >= 0.0, "chase_s": first_chase, "min_distance": min_distance, "max_visibility": max_visibility,
		"first_seen_s": first_seen}


func test_f5000_passagem_agachado_no_escuro_sobre_a_rota() -> void:
	var result: Dictionary = await _passage(Enums.Stance.CROUCH, "agachado")
	assert_true(bool(result["chase"]) or float(result["max_visibility"]) >= 0.2,
		"agachado sobre a rota (escuro): visto com visibilidade de confirmação (máx %.4f)" % float(result["max_visibility"]))


func test_f5000_passagem_rastejando_no_escuro_sobre_a_rota() -> void:
	var result: Dictionary = await _passage(Enums.Stance.CRAWL, "rastejando")
	note("rastejando sobre a rota: resultado %s" % str(result))
	assert_true(float(result["max_visibility"]) > 0.0, "rastejando sobre a rota: o Observer o vê (máx %.4f)" % float(result["max_visibility"]))


func test_f5000_passagem_em_pe_no_escuro_sobre_a_rota() -> void:
	var result: Dictionary = await _passage(Enums.Stance.STAND, "em pé")
	assert_true(float(result["max_visibility"]) > 0.0, "em pé sobre a rota: o Observer o vê (máx %.4f)" % float(result["max_visibility"]))
