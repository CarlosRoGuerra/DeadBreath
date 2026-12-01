extends TestCase
## F5-000 v2 (QA Engineer): verificação independente da correção do BUG-026 pelo Director (piso de luz de perto na faixa de
## D5-01 e limite de 0,3 m acima do olho). Jogador REAL (player.tscn) e sensor de Observer real, num mundo isolado. Caso do
## mezanino: uma borda elevada (plataforma em y = 1,15 m, sem guarda-corpo modelado) com o jogador na borda e o Observer no chão,
## atrás dela. Luz fixa de exposição 0 (pior caso). Não altera produção.

const LuzFixa := preload("res://tests/integration/qa/fixtures/f4011_luz_fixa.gd")
const PLAYER_SCENE: String = "res://components/player/player.tscn"
const EYE_HEIGHT: float = 1.62
const SIGHT_RANGE_M: float = 16.0
const FOV_DEG: float = 110.0
const TOL: float = 0.0005
const SETTLE_FRAMES: int = 12
const STANCE_FRAMES: int = 6
const PROBE_FRAMES: int = 4
const CONFIRM_MIN_CLOSE: float = 0.2
const LIGHT_FLOOR: float = 0.6
const PLATFORM_TOP_Y: float = 1.15
const PLATFORM_EDGE_Z: float = 0.0
const OBSERVER_Z: float = -0.6
const PLAYER_Z: float = 0.2
const PERIPHERAL_MAX_RISE_M: float = 0.3


func _floor(world: Node3D) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = Vector3(0.0, -0.5, 0.0)
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape_node.shape = box
	body.add_child(shape_node)
	world.add_child(body)


## Plataforma (mezanino): topo em PLATFORM_TOP_Y, borda em z = PLATFORM_EDGE_Z, estendendo-se para +z.
func _platform(world: Node3D) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = Vector3(0.0, PLATFORM_TOP_Y - 0.05, PLATFORM_EDGE_Z + 2.0)
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.0, 0.1, 4.0)
	shape_node.shape = box
	body.add_child(shape_node)
	world.add_child(body)


func _sensor(world: Node3D, yaw: float) -> VisionSensor:
	var sensor: VisionSensor = VisionSensor.new()
	sensor.position = Vector3(0.0, EYE_HEIGHT, OBSERVER_Z)
	sensor.rotation.y = yaw
	sensor.sight_range_m = SIGHT_RANGE_M
	sensor.fov_deg = FOV_DEG
	world.add_child(sensor)
	return sensor


func _player(world: Node3D) -> PlayerRoot:
	var packed: PackedScene = load(PLAYER_SCENE) as PackedScene
	var player: PlayerRoot = packed.instantiate() as PlayerRoot
	world.add_child(player)
	return player


func _set_stance(player: PlayerRoot, wanted: Enums.Stance) -> void:
	for attempt: int in range(8):
		var current: Enums.Stance = player.get_motor().get_stance()
		if current == wanted:
			break
		var input: MotorInput = MotorInput.new()
		# O motor usa crawl_pressed para sair de rastejar (vai a agachado) e para entrar em rastejar; crouch_pressed para
		# ficar em pé e agachar a partir de em pé.
		if current == Enums.Stance.CRAWL or wanted == Enums.Stance.CRAWL:
			input.crawl_pressed = true
		else:
			input.crouch_pressed = true
		player.get_motor().set_scripted_input(input)
		await wait_physics_frames(1)
		player.get_motor().set_scripted_input(MotorInput.new())
		await wait_physics_frames(STANCE_FRAMES)


func _centre(target: PerceivableTarget) -> Vector3:
	var points: PackedVector3Array = target.get_sample_points()
	var sum: Vector3 = Vector3.ZERO
	for point: Vector3 in points:
		sum += point
	return sum / float(points.size())


func _stance_name(stance: Enums.Stance) -> String:
	if stance == Enums.Stance.CRAWL:
		return "rastejando"
	if stance == Enums.Stance.CROUCH:
		return "agachado"
	return "em pé"


## Mede o jogador real na borda do mezanino, com a luz fixa de exposição 0, e devolve visibilidade e elevação do centro.
func _edge_measure(world: Node3D, sensor: VisionSensor, player: PlayerRoot, stance: Enums.Stance) -> Dictionary:
	await _set_stance(player, stance)
	var target: PerceivableTarget = player.get_node("PerceivableTarget") as PerceivableTarget
	var probe: LightExposureProbe = LuzFixa.new() as LightExposureProbe
	probe.set("exposure_value", 0.0)
	target.add_child(probe)
	target.set_light_probe(probe)
	player.teleport_to(Vector3(0.0, PLATFORM_TOP_Y, PLAYER_Z))
	await wait_physics_frames(PROBE_FRAMES + 8)
	var visibility: float = sensor.evaluate(target).visibility
	var centre: Vector3 = _centre(target)
	var rise: float = centre.y - sensor.global_position.y
	var distance_3d: float = (centre - sensor.global_position).length()
	var planar: float = Vector2(centre.x - sensor.global_position.x, centre.z - sensor.global_position.z).length()
	note("mezanino, %s na borda, atrás do Observer: centro a %.3f m no plano, %.3f m acima do olho (3D %.3f m); visibilidade %.4f" % [
		_stance_name(stance), planar, rise, distance_3d, visibility])
	return {"visibility": visibility, "rise": rise, "distance_3d": distance_3d, "planar": planar}


## Mezanino: rastejando e agachado (centro abaixo ou perto do olho) atrás, na borda, são vistos com o piso de perto; em pé, com o
## centro 0,39 m acima do olho, sai da faixa de perto e vale o cone (atrás: não visto).
func test_f5000_v2_mezanino_jogador_real_na_borda_atras_do_observer() -> void:
	var world: Node3D = add_isolated_world()
	_floor(world)
	_platform(world)
	var sensor: VisionSensor = _sensor(world, 0.0)
	var player: PlayerRoot = _player(world)
	await wait_physics_frames(SETTLE_FRAMES)
	var crawl: Dictionary = await _edge_measure(world, sensor, player, Enums.Stance.CRAWL)
	var crouch: Dictionary = await _edge_measure(world, sensor, player, Enums.Stance.CROUCH)
	var stand: Dictionary = await _edge_measure(world, sensor, player, Enums.Stance.STAND)
	assert_true(float(crawl["visibility"]) >= CONFIRM_MIN_CLOSE,
		"mezanino, rastejando na borda, atrás a 0,8 m: passa o mínimo de confirmação de perto (%.4f)" % float(crawl["visibility"]))
	assert_true(float(crouch["visibility"]) >= CONFIRM_MIN_CLOSE,
		"mezanino, agachado na borda, atrás a 0,8 m: passa o mínimo (%.4f)" % float(crouch["visibility"]))
	# Em pé: centro acima de 0,3 m do olho, então não é faixa de perto e o cone vale: atrás, não visto.
	assert_true(float(stand["rise"]) > PERIPHERAL_MAX_RISE_M,
		"precondição: em pé, o centro fica %.3f m acima do olho (acima do limite de 0,3 m)" % float(stand["rise"]))
	assert_almost_eq(float(stand["visibility"]), 0.0, TOL, "mezanino, em pé na borda, atrás: fora do cone e fora da faixa de perto, não visto")
	await release_and_flush(world)


## Controle: o mesmo jogador em pé na borda, com o Observer virado para o mezanino (dentro do cone), é visto.
func test_f5000_v2_controle_mezanino_em_pe_de_frente_e_visto() -> void:
	var world: Node3D = add_isolated_world()
	_floor(world)
	_platform(world)
	var sensor: VisionSensor = _sensor(world, PI)
	var player: PlayerRoot = _player(world)
	await wait_physics_frames(SETTLE_FRAMES)
	var stand: Dictionary = await _edge_measure(world, sensor, player, Enums.Stance.STAND)
	assert_true(float(stand["visibility"]) > 0.0, "controle: em pé na borda, de frente (no cone), é visto (%.4f)" % float(stand["visibility"]))
	await release_and_flush(world)


## Rastejando e agachado, atrás a 0,8 e 1,0 m, no ar na borda: a elevação fica abaixo do limite e o piso de perto vale.
func test_f5000_v2_rastejando_atras_a_0_8_e_1_0_m_no_plano_e_visto() -> void:
	var world: Node3D = add_isolated_world()
	_floor(world)
	var sensor: VisionSensor = _sensor(world, 0.0)
	var player: PlayerRoot = _player(world)
	await wait_physics_frames(SETTLE_FRAMES)
	await _set_stance(player, Enums.Stance.CRAWL)
	var target: PerceivableTarget = player.get_node("PerceivableTarget") as PerceivableTarget
	var probe: LightExposureProbe = LuzFixa.new() as LightExposureProbe
	probe.set("exposure_value", 0.0)
	target.add_child(probe)
	target.set_light_probe(probe)
	var results: Array = []
	for offset: float in [0.8, 1.0]:
		player.teleport_to(Vector3(0.0, 0.0, OBSERVER_Z + offset))
		await wait_physics_frames(PROBE_FRAMES + 8)
		var visibility: float = sensor.evaluate(target).visibility
		var centre: Vector3 = _centre(target)
		results.append(visibility)
		note("rastejando atrás a %.1f m no chão: centro %.3f m acima do olho; visibilidade %.4f" % [offset, centre.y - sensor.global_position.y, visibility])
		assert_true(visibility >= CONFIRM_MIN_CLOSE, "rastejando atrás a %.1f m, no escuro: passa o mínimo de confirmação de perto (%.4f)" % [offset, visibility])
	await release_and_flush(world)
