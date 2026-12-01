extends TestCase
## F5-000 / D5-01 (QA Engineer): medição com o JOGADOR REAL (player.tscn: marcadores de amostra, altura dos olhos e postura
## do motor) contra um VisionSensor de Observer, num mundo isolado. Não altera produção. A sonda de luz do jogador é trocada por
## uma fixa de exposição 0 (pior caso de luz para o inimigo) só nesta medição; a troca é declarada nas notas.

const LuzFixa := preload("res://tests/integration/qa/fixtures/f4011_luz_fixa.gd")
const PLAYER_SCENE: String = "res://components/player/player.tscn"
const EYE: Vector3 = Vector3(0.0, 1.62, 0.0)
const SIGHT_RANGE_M: float = 16.0
const FOV_DEG: float = 110.0
const SETTLE_FRAMES: int = 12
const STANCE_FRAMES: int = 6
const PROBE_SETTLE_FRAMES: int = 4
const CONFIRM_MIN_CLOSE: float = 0.2
const BEHIND_OFFSETS: Array[float] = [0.3, 0.5, 0.8, 1.0, 1.2, 1.5, 2.0]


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


func _sensor(world: Node3D) -> VisionSensor:
	var sensor: VisionSensor = VisionSensor.new()
	sensor.position = EYE
	sensor.sight_range_m = SIGHT_RANGE_M
	sensor.fov_deg = FOV_DEG
	world.add_child(sensor)
	return sensor


func _player(world: Node3D) -> PlayerRoot:
	var packed: PackedScene = load(PLAYER_SCENE) as PackedScene
	var player: PlayerRoot = packed.instantiate() as PlayerRoot
	world.add_child(player)
	return player


## Muda a postura pelos comandos reais do motor (um aperto por tick) até a postura pedida.
func _set_stance(player: PlayerRoot, wanted: Enums.Stance) -> void:
	for attempt: int in range(8):
		var current: Enums.Stance = player.get_motor().get_stance()
		if current == wanted:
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


## Centro do alvo como o sensor o vê: média dos marcadores de amostra do jogador (já atualizados pelo jogador).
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


## Tabela: postura × posição (atrás, lado, frente), com a visibilidade do sensor do Observer. Luz fixa de exposição 0.
func _table(world: Node3D, sensor: VisionSensor, player: PlayerRoot, stance: Enums.Stance) -> Array:
	await _set_stance(player, stance)
	var target: PerceivableTarget = player.get_node("PerceivableTarget") as PerceivableTarget
	var probe: LightExposureProbe = LuzFixa.new() as LightExposureProbe
	probe.set("exposure_value", 0.0)
	target.add_child(probe)
	target.set_light_probe(probe)
	var rows: Array = []
	var positions: Array = []
	for offset: float in BEHIND_OFFSETS:
		positions.append(["atrás %.1f m" % offset, Vector3(0.0, 0.0, offset)])
	positions.append(["ao lado 1,2 m", Vector3(1.2, 0.0, 0.0)])
	positions.append(["ao lado 2,0 m", Vector3(2.0, 0.0, 0.0)])
	positions.append(["à frente 1,5 m (controle, no cone)", Vector3(0.0, 0.0, -1.5)])
	for entry: Array in positions:
		player.teleport_to(entry[1] as Vector3)
		await wait_physics_frames(PROBE_SETTLE_FRAMES)
		var centre: Vector3 = _centre(target)
		var visibility: float = sensor.evaluate(target).visibility
		rows.append([str(entry[0]), (centre - EYE).length(), visibility])
		note("%s, %s: centro a %.3f m do olho em 3D; visibilidade %.4f" % [
			_stance_name(stance), str(entry[0]), (centre - EYE).length(), visibility])
	return rows


func _visibility_at(rows: Array, label: String) -> float:
	for row: Array in rows:
		if str(row[0]) == label:
			return float(row[2])
	return -1.0


func test_d501_jogador_real_em_pe_agachado_e_rastejando_atras_do_observer() -> void:
	var world: Node3D = add_isolated_world()
	_floor(world)
	var sensor: VisionSensor = _sensor(world)
	var player: PlayerRoot = _player(world)
	await wait_physics_frames(SETTLE_FRAMES)
	var stand: Array = await _table(world, sensor, player, Enums.Stance.STAND)
	var crouch: Array = await _table(world, sensor, player, Enums.Stance.CROUCH)
	var crawl: Array = await _table(world, sensor, player, Enums.Stance.CRAWL)
	# D5-01: colado (até 1,0 m no plano), em qualquer direção, o jogador é visto na postura que confirma.
	assert_true(_visibility_at(crouch, "atrás 0.5 m") >= CONFIRM_MIN_CLOSE,
		"agachado atrás a 0,5 m, no escuro: visto e passa do mínimo de confirmação (%.4f)" % _visibility_at(crouch, "atrás 0.5 m"))
	assert_true(_visibility_at(stand, "atrás 0.5 m") >= CONFIRM_MIN_CLOSE,
		"em pé atrás a 0,5 m, no escuro: visto e passa do mínimo (%.4f)" % _visibility_at(stand, "atrás 0.5 m"))
	# Fora do cone e de 1,0 m no plano: não visto (1,2 m e 2,0 m).
	assert_almost_eq(_visibility_at(crouch, "atrás 1.2 m"), 0.0, 0.0005, "agachado atrás a 1,2 m: não visto")
	assert_almost_eq(_visibility_at(crawl, "atrás 1.2 m"), 0.0, 0.0005, "rastejando atrás a 1,2 m: não visto")
	assert_almost_eq(_visibility_at(stand, "ao lado 2,0 m"), 0.0, 0.0005, "em pé ao lado a 2,0 m: não visto")
	assert_almost_eq(_visibility_at(crawl, "ao lado 2,0 m"), 0.0, 0.0005, "rastejando ao lado a 2,0 m: não visto")
	# Observado (candidato F5-000): rastejando no escuro, a visibilidade cai do piso de luz (0,208; confirma) para o piso
	# escuro (0,035; não confirma) quando o centro passa de 1,5 m do olho em 3D: entre 0,5 m e 0,8 m no plano. A regra de 1,0 m
	# do D5-01 vale até 1,0 m, então rastejando a 0,8 e 1,0 m é visto, mas abaixo do mínimo de confirmação.
	var crawl_05: float = _visibility_at(crawl, "atrás 0.5 m")
	var crawl_08: float = _visibility_at(crawl, "atrás 0.8 m")
	var crawl_10: float = _visibility_at(crawl, "atrás 1.0 m")
	# Director, depois da correção do BUG-026: na faixa de perto o piso de luz vale; rastejando confirma até 1,0 m.
	assert_true(crawl_05 >= CONFIRM_MIN_CLOSE and crawl_08 >= CONFIRM_MIN_CLOSE and crawl_10 >= CONFIRM_MIN_CLOSE,
		"BUG-026 corrigido: rastejando no escuro confirma a 0,5 m (%.4f), a 0,8 m (%.4f) e a 1,0 m (%.4f)" % [
			crawl_05, crawl_08, crawl_10])
