extends TestCase
## F5-000 / D5-01 (QA Engineer): verificação independente do VisionSensor com a regra de percepção de perto (distância no
## plano ≤ 1,0 m dispensa o cone). Sensor real, alvos com marcadores e sonda de luz fixa (exposição 0 = pior caso de luz).
## Fórmula de DATA §3.2 (inalterada): vis = los · distância · luz · postura · (1 − ocultação), com distância = 1 − (d/16)²
## com d a distância 3D do olho ao CENTRO do alvo; luz = lerp(0,1; 1,0; exposição) com piso de 0,6 quando d ≤ 1,5 m (3D);
## postura agachado 0,6 e rastejando 0,35. Fora do alcance, do cone (fora de 1,0 m no plano) ou sem linha de visão: zero.

const LuzFixa := preload("res://tests/integration/qa/fixtures/f4011_luz_fixa.gd")
const DOOR_SCENE: String = "res://components/world/door.tscn"
const EYE: Vector3 = Vector3(0.0, 1.62, 0.0)
const SIGHT_RANGE_M: float = 16.0
const FOV_DEG: float = 110.0
const TOL: float = 0.0005
const SETTLE_FRAMES: int = 3
const LIGHT_FLOOR_RANGE_M: float = 1.5
const LIGHT_FLOOR: float = 0.6
const LIGHT_DARK: float = 0.1
const CONFIRM_MIN_CLOSE: float = 0.2
const WALL_LAYER: int = 1


func _sensor(world: Node3D) -> VisionSensor:
	var sensor: VisionSensor = VisionSensor.new()
	sensor.position = EYE
	sensor.sight_range_m = SIGHT_RANGE_M
	sensor.fov_deg = FOV_DEG
	world.add_child(sensor)
	return sensor


## Alvo em `at` com marcadores em `heights` (cabeça, tronco, pés), postura `stance` e sonda de luz fixa `exposure`.
func _target(world: Node3D, at: Vector3, heights: Array[float], stance: Enums.Stance, exposure: float) -> PerceivableTarget:
	var target: PerceivableTarget = PerceivableTarget.new()
	target.position = at
	world.add_child(target)
	var typed: Array[Marker3D] = []
	for height: float in heights:
		var marker: Marker3D = Marker3D.new()
		marker.position = Vector3(0.0, height, 0.0)
		target.add_child(marker)
		typed.append(marker)
	target.sample_points = typed
	target.set_stance(stance)
	var probe: LightExposureProbe = LuzFixa.new() as LightExposureProbe
	probe.set("exposure_value", exposure)
	target.add_child(probe)
	target.set_light_probe(probe)
	return target


func _crawl(world: Node3D, at: Vector3) -> PerceivableTarget:
	return _target(world, at, [0.3, 0.2, 0.1], Enums.Stance.CRAWL, 0.0)


func _crouch(world: Node3D, at: Vector3) -> PerceivableTarget:
	return _target(world, at, [1.0, 0.7, 0.1], Enums.Stance.CROUCH, 0.0)


func _stand(world: Node3D, at: Vector3) -> PerceivableTarget:
	return _target(world, at, [1.5, 1.0, 0.5], Enums.Stance.STAND, 0.0)


func _wall(world: Node3D, centre: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = centre
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	body.add_child(shape_node)
	world.add_child(body)


## Centro do alvo: média dos marcadores (mesma regra do PerceivableTarget), em coordenadas do mundo.
func _centre(target: PerceivableTarget) -> Vector3:
	var points: PackedVector3Array = target.get_sample_points()
	var sum: Vector3 = Vector3.ZERO
	for point: Vector3 in points:
		sum += point
	return sum / float(points.size())


## Visibilidade esperada pela fórmula para o alvo no escuro (exposição 0): distância 3D ao centro, piso de luz até 1,5 m 3D.
func _expected_dark(centre: Vector3, stance_factor: float) -> float:
	var d3: float = (centre - EYE).length()
	var light: float = LIGHT_FLOOR if d3 <= LIGHT_FLOOR_RANGE_M else LIGHT_DARK
	return (1.0 - pow(d3 / SIGHT_RANGE_M, 2.0)) * light * stance_factor


## Rastejando colado (0,5 m no plano) atrás, no escuro. O centro fica 1,4 m abaixo do olho: a distância 3D (1,5 m) já passa do
## piso de luz, então a visibilidade cai para o piso escuro. É o resultado medido, comparado com o mínimo de confirmação de 0,2.
func test_d501_rastejando_colado_atras_no_escuro_e_avaliado() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var target: PerceivableTarget = _crawl(world, Vector3(0.0, 0.0, 0.5))
	await wait_physics_frames(SETTLE_FRAMES)
	var visibility: float = sensor.evaluate(target).visibility
	var centre: Vector3 = _centre(target)
	note("rastejando colado atrás (0,5 m no plano, escuro): centro a %.3f m do olho em 3D; visibilidade %.4f; fórmula %.4f; mínimo de confirmação de perto %.2f" % [
		(centre - EYE).length(), visibility, _expected_dark(centre, 0.35), CONFIRM_MIN_CLOSE])
	# Director, depois da correção do BUG-026: na faixa de perto (D5-01) o piso de luz de 0,6 vale mesmo com a distância 3D
	# acima de 1,5 m.
	var d3: float = (centre - EYE).length()
	assert_almost_eq(visibility, (1.0 - pow(d3 / SIGHT_RANGE_M, 2.0)) * LIGHT_FLOOR * 0.35, TOL,
		"rastejando colado atrás, no escuro: piso de luz de perto")
	assert_true(visibility >= CONFIRM_MIN_CLOSE,
		"BUG-026 corrigido: rastejando colado a 0,5 m no plano, no escuro, passa do mínimo de confirmação (%.3f)" % visibility)


func test_d501_agachado_colado_atras_no_escuro_e_visto() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var target: PerceivableTarget = _crouch(world, Vector3(0.0, 0.0, 0.5))
	await wait_physics_frames(SETTLE_FRAMES)
	var centre: Vector3 = _centre(target)
	var visibility: float = sensor.evaluate(target).visibility
	assert_almost_eq(visibility, _expected_dark(centre, 0.6), TOL, "agachado colado atrás, no escuro: visto pela fórmula")
	assert_true(visibility >= CONFIRM_MIN_CLOSE, "agachado colado atrás, no escuro: passa o mínimo de confirmação de perto (%.3f)" % visibility)


func test_d501_em_pe_colado_atras_no_escuro_e_visto() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var target: PerceivableTarget = _stand(world, Vector3(0.0, 0.0, 0.5))
	await wait_physics_frames(SETTLE_FRAMES)
	assert_almost_eq(sensor.evaluate(target).visibility, _expected_dark(_centre(target), 1.0), TOL, "em pé colado atrás, no escuro: visto pela fórmula")


## Limite de 1,0 m no plano, em pé: 0,99 m atrás é visto; 1,01 m atrás (fora do disco e do cone) não é.
func test_d501_limite_de_1_metro_no_plano() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var inside: PerceivableTarget = _stand(world, Vector3(0.0, 0.0, 0.99))
	var outside: PerceivableTarget = _stand(world, Vector3(0.0, 0.0, 1.01))
	await wait_physics_frames(SETTLE_FRAMES)
	assert_almost_eq(sensor.evaluate(inside).visibility, _expected_dark(_centre(inside), 1.0), TOL, "0,99 m atrás, em pé: visto")
	assert_almost_eq(sensor.evaluate(outside).visibility, 0.0, TOL, "1,01 m atrás (fora do disco e do cone): não visto")


## Fora do cone e fora de 1,0 m no plano: nada de visão, a 1,2 m e 2,0 m, de lado e atrás, em todas as posturas.
func test_d501_1_2_a_2_0_m_fora_do_cone_nao_sao_vistos() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var cases: Array = [
		["rastejando 1,2 m ao lado", _crawl(world, Vector3(1.2, 0.0, 0.0))],
		["agachado 1,2 m atrás", _crouch(world, Vector3(0.0, 0.0, 1.2))],
		["agachado 1,5 m ao lado", _crouch(world, Vector3(-1.5, 0.0, 0.0))],
		["em pé 2,0 m ao lado", _stand(world, Vector3(2.0, 0.0, 0.0))],
		["em pé 2,0 m atrás", _stand(world, Vector3(0.0, 0.0, 2.0))],
		["rastejando 2,0 m na diagonal atrás", _crawl(world, Vector3(1.414, 0.0, 1.414))],
	]
	await wait_physics_frames(SETTLE_FRAMES)
	for case: Array in cases:
		var label: String = str(case[0])
		var target: PerceivableTarget = case[1] as PerceivableTarget
		var visibility: float = sensor.evaluate(target).visibility
		assert_almost_eq(visibility, 0.0, TOL, "%s: não visto (visibilidade %.4f)" % [label, visibility])


## Controle: o cone segue valendo à frente. Rastejando a 1,5 m à frente, dentro do cone: visto pela fórmula.
func test_d501_controle_cone_a_frente_e_avaliado_pela_formula() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var target: PerceivableTarget = _crawl(world, Vector3(0.0, 0.0, -1.5))
	await wait_physics_frames(SETTLE_FRAMES)
	assert_almost_eq(sensor.evaluate(target).visibility, _expected_dark(_centre(target), 0.35), TOL, "rastejando a 1,5 m à frente: pela fórmula")


## D5-01 usa distância no PLANO. Agachado, 0,9 m ao lado: a distância 3D é 1,36 m (centro 0,6 m abaixo do olho), mas a regra
## vale pelo plano e o piso de luz ainda cobre (1,36 m ≤ 1,5 m). Visto.
func test_d501_agachado_0_9_m_ao_lado_e_visto() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var target: PerceivableTarget = _crouch(world, Vector3(0.9, 0.0, 0.0))
	await wait_physics_frames(SETTLE_FRAMES)
	var centre: Vector3 = _centre(target)
	note("agachado 0,9 m ao lado: centro a %.2f m do olho em 3D; visibilidade %.4f" % [(centre - EYE).length(), sensor.evaluate(target).visibility])
	assert_almost_eq(sensor.evaluate(target).visibility, _expected_dark(centre, 0.6), TOL, "agachado a 0,9 m no plano, ao lado: visto pela fórmula")


## Atrás de uma parede de 0,1 m, colado, rastejando: a linha de visão vale.
func test_d501_rastejando_colado_atras_de_parede_nao_e_visto() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	var target: PerceivableTarget = _crawl(world, Vector3(0.0, 0.0, 0.5))
	_wall(world, Vector3(0.0, 1.5, 0.25), Vector3(4.0, 3.0, 0.1))
	await wait_physics_frames(SETTLE_FRAMES)
	assert_almost_eq(sensor.evaluate(target).visibility, 0.0, TOL, "rastejando colado atrás de parede: não visto")


## Porta fechada (door.tscn real, painel em x ∈ [0; 0,9]) entre o sensor e o alvo colado do outro lado. Controle sem porta.
func test_d501_jogador_colado_atras_de_porta_fechada_nao_e_visto() -> void:
	var world: Node3D = add_isolated_world()
	var sensor: VisionSensor = _sensor(world)
	sensor.position = Vector3(0.45, 1.62, 0.5)
	var target: PerceivableTarget = _crouch(world, Vector3(0.45, 0.0, -0.5))
	await wait_physics_frames(SETTLE_FRAMES)
	var without_door: float = sensor.evaluate(target).visibility
	var door_scene: PackedScene = load(DOOR_SCENE) as PackedScene
	var door: Node3D = door_scene.instantiate() as Node3D
	world.add_child(door)
	await wait_physics_frames(SETTLE_FRAMES)
	var with_door: float = sensor.evaluate(target).visibility
	note("porta fechada: visibilidade atrás da porta %.4f; sem a porta (controle) %.4f" % [with_door, without_door])
	assert_true(without_door > 0.0, "controle: sem a porta, o alvo agachado colado é visto")
	assert_almost_eq(with_door, 0.0, TOL, "atrás da porta fechada, agachado colado: não visto")
