extends TestCase
## F5-000 (QA Engineer): mapa dos esconderijos da sandbox_ia fora da rota do Observer, com exposição à luz medida pelo
## próprio jogador (sonda real). Só leitura do mundo: não sai da cena e não toca na IA. Usado para escolher o ponto da fase
## (a) do playtest (D5-01): mais de 1 m do caminho do Observer.

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const GRID_STEP_M: float = 0.5
const ROUTE_CLEAR_M: float = 2.0
const WALKABLE_TOL_M: float = 0.1
const LIGHT_SETTLE_FRAMES: int = 30


func _flat_distance_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pa: Vector2 = Vector2(p.x, p.z)
	var va: Vector2 = Vector2(a.x, a.z)
	var vb: Vector2 = Vector2(b.x, b.z)
	var ab: Vector2 = vb - va
	var length_sq: float = ab.length_squared()
	var t: float = 0.0 if length_sq <= 0.0 else clampf((pa - va).dot(ab) / length_sq, 0.0, 1.0)
	return (pa - (va + ab * t)).length()


func test_f5000_mapa_de_esconderijos_fora_da_rota() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var map: RID = observer.get_world_3d().navigation_map
	# Caminho real do Observer: a sequência de pontos de ronda ligada pela malha (ida e volta).
	var route: PackedVector3Array = observer.patrol_route()
	var polyline: Array[Vector3] = []
	for index: int in range(route.size()):
		var a: Vector3 = route[index]
		var b: Vector3 = route[(index + 1) % route.size()]
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, a, b, true)
		for point: Vector3 in path:
			polyline.append(point)
	var segments: Array = []
	for index: int in range(polyline.size() - 1):
		segments.append([polyline[index], polyline[index + 1]])
	note("rota do Observer: %d pontos de ronda; %d segmentos de caminho" % [route.size(), segments.size()])
	# Pontos andáveis em grade, a pelo menos ROUTE_CLEAR_M do caminho.
	var candidates: Array[Vector3] = []
	var x: float = -2.0
	while x <= 24.0:
		var z: float = -7.5
		while z <= 2.5:
			var sample: Vector3 = Vector3(x, 0.0, z)
			var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, sample)
			if _flat_distance_to_segment(closest, closest, closest) <= WALKABLE_TOL_M \
					and Vector2(closest.x - x, closest.z - z).length() <= WALKABLE_TOL_M:
				var clearance: float = INF
				for seg: Array in segments:
					clearance = minf(clearance, _flat_distance_to_segment(closest, seg[0] as Vector3, seg[1] as Vector3))
				if clearance >= ROUTE_CLEAR_M:
					candidates.append(closest)
			z += GRID_STEP_M
		x += GRID_STEP_M
	note("pontos andáveis a pelo menos %.1f m do caminho: %d" % [ROUTE_CLEAR_M, candidates.size()])
	# Exposição medida pelo jogador parado em cada candidato (sonda de luz real do jogador).
	var rows: Array = []
	for candidate: Vector3 in candidates:
		player.teleport_to(candidate)
		player.get_motor().set_scripted_input(MotorInput.new())
		await wait_physics_frames(LIGHT_SETTLE_FRAMES)
		var exposure: float = player.get_light_probe().get_exposure()
		rows.append([exposure, candidate])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var listed: int = 0
	for row: Array in rows:
		if listed >= 40:
			break
		var candidate_pos: Vector3 = row[1] as Vector3
		var clearance_here: float = INF
		for seg: Array in segments:
			clearance_here = minf(clearance_here, _flat_distance_to_segment(candidate_pos, seg[0] as Vector3, seg[1] as Vector3))
		note("candidato %s: exposição %.3f; distância ao caminho do Observer %.2f m" % [str(candidate_pos), float(row[0]), clearance_here])
		listed += 1
	note("total de candidatos medidos: %d" % rows.size())
	assert_true(rows.size() > 0, "há pontos andáveis a mais de %.1f m do caminho do Observer" % ROUTE_CLEAR_M)
	await release_and_flush(root)
