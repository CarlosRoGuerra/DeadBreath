extends TestCase
## F5-000 v2 (QA Engineer): passagem real do Observer (patrulha natural da sandbox_ia) por um jogador REAL, no escuro, a 0,8 a
## 1,0 m da rota de ronda (rota de navegação entre os pontos de ronda), nas três posturas, no MESMO ponto. Mede: distância em que
## o Observer vê o jogador pela primeira vez, a visibilidade máxima e se entra em CHASE. A confirmação acumula visibilidade ×
## tempo (DATA §3.3: teto de visual_confirm_time_s = 0,6), então uma passagem rápida pode não completar; o teste registra isso.
## Não altera produção.

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const WINDOW_S: int = 40
const STANCE_FRAMES: int = 6
const GRID_STEP_M: float = 0.25
const BAND_MIN_M: float = 0.8
const BAND_MAX_M: float = 1.0
const MAX_CANDIDATES: int = 40
const PASS_MIN_M: float = 0.6
const PASS_MAX_M: float = 1.2
const CONFIRM_MIN_CLOSE: float = 0.2


func _load_level() -> Node:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	return root


func _flat_distance_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pa: Vector2 = Vector2(p.x, p.z)
	var va: Vector2 = Vector2(a.x, a.z)
	var vb: Vector2 = Vector2(b.x, b.z)
	var ab: Vector2 = vb - va
	var length_sq: float = ab.length_squared()
	var t: float = 0.0 if length_sq <= 0.0 else clampf((pa - va).dot(ab) / length_sq, 0.0, 1.0)
	return (pa - (va + ab * t)).length()


func _set_stance(player: PlayerRoot, wanted: Enums.Stance) -> void:
	for attempt: int in range(8):
		var current: Enums.Stance = player.get_motor().get_stance()
		if current == wanted:
			break
		var input: MotorInput = MotorInput.new()
		if current == Enums.Stance.CRAWL or wanted == Enums.Stance.CRAWL:
			input.crawl_pressed = true
		else:
			input.crouch_pressed = true
		player.get_motor().set_scripted_input(input)
		await wait_physics_frames(1)
		player.get_motor().set_scripted_input(MotorInput.new())
		await wait_physics_frames(STANCE_FRAMES)


## Escolhe o ponto mais escuro a 0,8–1,0 m da rota (o mesmo critério nas três posturas: a luz medida pela sonda real).
func _darkest_band_point(root: Node, observer: EnemyController, player: PlayerRoot) -> Vector3:
	var map: RID = observer.get_world_3d().navigation_map
	var route: PackedVector3Array = observer.patrol_route()
	var segments: Array = []
	for index: int in range(route.size()):
		var a: Vector3 = route[index]
		var b: Vector3 = route[(index + 1) % route.size()]
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, a, b, true)
		for step: int in range(path.size() - 1):
			segments.append([path[step], path[step + 1]])
	var candidates: Array[Vector3] = []
	var x: float = 2.0
	while x <= 12.0:
		var z: float = -4.0
		while z <= 0.5:
			var sample: Vector3 = Vector3(x, 0.0, z)
			var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, sample)
			if Vector2(closest.x - x, closest.z - z).length() <= 0.1:
				var clearance: float = INF
				for seg: Array in segments:
					clearance = minf(clearance, _flat_distance_to_segment(closest, seg[0] as Vector3, seg[1] as Vector3))
				if clearance >= BAND_MIN_M and clearance <= BAND_MAX_M:
					candidates.append(closest)
			z += GRID_STEP_M
		x += GRID_STEP_M
	assert_true(candidates.size() > 0, "há pontos andáveis a 0,8–1,0 m da rota de ronda (%d)" % candidates.size())
	var darkest: Vector3 = candidates[0]
	var darkest_exposure: float = INF
	var checked: int = 0
	for candidate: Vector3 in candidates:
		if checked >= MAX_CANDIDATES:
			break
		player.teleport_to(candidate)
		player.get_motor().set_scripted_input(MotorInput.new())
		await wait_physics_frames(4)
		var exposure: float = player.get_light_probe().get_exposure()
		if exposure < darkest_exposure:
			darkest_exposure = exposure
			darkest = candidate
		checked += 1
	note("pontos a 0,8–1,0 m da rota: %d; medidos %d; o mais escuro %s (exposição %.2f)" % [
		candidates.size(), checked, str(darkest), darkest_exposure])
	return darkest


## Uma passagem: o jogador na postura `stance` no ponto escolhido, o Observer em patrulha natural por WINDOW_S segundos.
func _passage(stance: Enums.Stance, label: String) -> Dictionary:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var spot: Vector3 = await _darkest_band_point(root, observer, player)
	player.teleport_to(spot)
	player.get_motor().set_scripted_input(MotorInput.new())
	await _set_stance(player, stance)
	player.teleport_to(spot)
	await wait_physics_frames(STANCE_FRAMES)
	var first_seen: float = -1.0
	var distance_when_seen: float = -1.0
	var first_chase: float = -1.0
	var max_visibility: float = 0.0
	var exposure_here: float = player.get_light_probe().get_exposure()
	for frame: int in range(WINDOW_S * SECOND):
		await wait_physics_frames(1)
		var t: float = float(frame) / SECOND
		var distance: float = Vector2(observer.global_position.x - player.global_position.x,
			observer.global_position.z - player.global_position.z).length()
		var batch: PerceptBatch = observer.last_batch()
		if batch != null:
			for percept: VisualPercept in batch.visual:
				max_visibility = maxf(max_visibility, percept.visibility)
				if first_seen < 0.0 and percept.visibility > 0.0:
					first_seen = t
					distance_when_seen = distance
		if first_chase < 0.0 and observer.get_state() == Enums.EnemyState.CHASE:
			first_chase = t
	note("%s no escuro (exposição %.2f), a 0,8–1,0 m da rota: vê o jogador em %.2f s, a %.2f m; visibilidade máxima %.4f; CHASE %s (em %.2f s)" % [
		label, exposure_here, first_seen, distance_when_seen, max_visibility, str(first_chase >= 0.0), first_chase])
	await release_and_flush(root)
	return {"first_seen": first_seen, "distance_when_seen": distance_when_seen, "max_visibility": max_visibility,
		"chase": first_chase >= 0.0, "chase_s": first_chase}


func test_f5000_v2_rastejando_a_0_8_a_1_0_m_da_rota_no_escuro() -> void:
	var result: Dictionary = await _passage(Enums.Stance.CRAWL, "rastejando")
	assert_true(float(result["first_seen"]) >= 0.0, "rastejando: o Observer vê o jogador na passagem")
	assert_true(float(result["distance_when_seen"]) >= PASS_MIN_M and float(result["distance_when_seen"]) <= PASS_MAX_M,
		"rastejando: a passagem é a %.2f m do jogador (faixa de 0,6 a 1,2 m)" % float(result["distance_when_seen"]))
	# Correção do BUG-026: visto com o piso de perto, acima do mínimo de confirmação (0,2), e não o piso escuro (0,035).
	assert_true(float(result["max_visibility"]) >= CONFIRM_MIN_CLOSE,
		"rastejando a 0,8–1,0 m, no escuro: visibilidade acima do mínimo de confirmação (máx %.4f; antes da correção 0,035)" % float(result["max_visibility"]))


func test_f5000_v2_agachado_a_0_8_a_1_0_m_da_rota_no_escuro() -> void:
	var result: Dictionary = await _passage(Enums.Stance.CROUCH, "agachado")
	assert_true(float(result["max_visibility"]) >= CONFIRM_MIN_CLOSE,
		"agachado a 0,8–1,0 m, no escuro: visibilidade acima do mínimo (máx %.4f)" % float(result["max_visibility"]))


func test_f5000_v2_em_pe_a_0_8_a_1_0_m_da_rota_no_escuro() -> void:
	var result: Dictionary = await _passage(Enums.Stance.STAND, "em pé")
	assert_true(float(result["max_visibility"]) >= CONFIRM_MIN_CLOSE,
		"em pé a 0,8–1,0 m, no escuro: visibilidade acima do mínimo (máx %.4f)" % float(result["max_visibility"]))
