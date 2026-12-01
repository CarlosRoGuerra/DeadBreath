extends TestCase
## F5-000 (QA Engineer): quantos quadros de patrulha cada ponto candidato fica DENTRO DO CONE do Observer (16 m, 110°,
## só ângulo, sem linha de visão), na patrulha natural da sandbox_ia. Um único passe: a patrulha não muda por causa do
## jogador (ele não está lá). Só leitura. Serve para dizer se há ponto fora do cone durante toda a ronda.

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const GRID_STEP_M: float = 0.5
const CANDIDATE_CLEAR_M: float = 2.0
const WINDOW_S: int = 40
const HALF_FOV_DEG: float = 55.0
const RANGE_M: float = 16.0


func _flat_distance_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pa: Vector2 = Vector2(p.x, p.z)
	var va: Vector2 = Vector2(a.x, a.z)
	var vb: Vector2 = Vector2(b.x, b.z)
	var ab: Vector2 = vb - va
	var length_sq: float = ab.length_squared()
	var t: float = 0.0 if length_sq <= 0.0 else clampf((pa - va).dot(ab) / length_sq, 0.0, 1.0)
	return (pa - (va + ab * t)).length()


func test_f5000_pontos_fora_do_cone_durante_a_ronda() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var map: RID = observer.get_world_3d().navigation_map
	var route: PackedVector3Array = observer.patrol_route()
	var segments: Array = []
	for index: int in range(route.size()):
		var a: Vector3 = route[index]
		var b: Vector3 = route[(index + 1) % route.size()]
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, a, b, true)
		for step: int in range(path.size() - 1):
			segments.append([path[step], path[step + 1]])
	# Candidatos andáveis, a pelo menos CANDIDATE_CLEAR_M do caminho.
	var candidates: Array[Vector3] = []
	var clearances: Array[float] = []
	var x: float = -2.0
	while x <= 24.0:
		var z: float = -7.5
		while z <= 2.5:
			var sample: Vector3 = Vector3(x, 0.0, z)
			var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, sample)
			if Vector2(closest.x - x, closest.z - z).length() <= 0.1:
				var clearance: float = INF
				for seg: Array in segments:
					clearance = minf(clearance, _flat_distance_to_segment(closest, seg[0] as Vector3, seg[1] as Vector3))
				if clearance >= CANDIDATE_CLEAR_M:
					candidates.append(closest)
					clearances.append(clearance)
			z += GRID_STEP_M
		x += GRID_STEP_M
	var cone_frames: Array[int] = []
	for _i: int in range(candidates.size()):
		cone_frames.append(0)
	var frames: int = WINDOW_S * SECOND
	var cos_half: float = cos(deg_to_rad(HALF_FOV_DEG))
	for frame: int in range(frames):
		await wait_physics_frames(1)
		var origin: Vector3 = observer.global_position + Vector3(0.0, 1.62, 0.0)
		var forward: Vector3 = -observer.global_transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		for index: int in range(candidates.size()):
			var to_c: Vector3 = candidates[index] - observer.global_position
			to_c.y = 0.0
			var distance: float = to_c.length()
			if distance <= 0.001 or distance > RANGE_M:
				continue
			if forward.dot(to_c.normalized()) >= cos_half:
				cone_frames[index] = cone_frames[index] + 1
	var zero: Array = []
	var best: int = 0
	for index: int in range(candidates.size()):
		if cone_frames[index] == 0:
			zero.append([str(candidates[index]), clearances[index]])
	for index: int in range(candidates.size()):
		best = maxi(best, cone_frames[index])
	note("candidatos andáveis a pelo menos %.1f m da rota: %d; fora do cone durante toda a ronda de %d s: %d" % [
		CANDIDATE_CLEAR_M, candidates.size(), WINDOW_S, zero.size()])
	for entry: Array in zero:
		note("fora do cone sempre: %s, a %.2f m da rota" % [str(entry[0]), float(entry[1])])
	note("pior caso (mais quadros no cone) entre os candidatos: %d de %d quadros" % [best, frames])
	assert_true(candidates.size() > 0, "há candidatos andáveis fora da rota para medir o cone")
	await release_and_flush(root)
