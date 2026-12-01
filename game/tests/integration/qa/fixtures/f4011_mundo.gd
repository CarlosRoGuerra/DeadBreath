extends RefCounted
## Fixtures da validação independente da Fase 4 (F4-011, QA Engineer). Pasta "fixtures": o runner não a descobre.
## Helpers escritos pelo QA, sem reutilizar os cenários dos implementadores: caixas de bloqueio de visão, alvo com um
## ponto de amostra à altura dos olhos do Observer (distância exata), luz fixa e nomes legíveis de estado. Sem asserts.

const LAYER_WORLD_STATIC: int = 1
const LAYER_WORLD_DYNAMIC: int = 2
const LAYER_VISION_OCCLUDER: int = 64
const EYE_HEIGHT_M: float = 1.62
const FixedLightScript: GDScript = preload("res://tests/integration/qa/fixtures/f4011_luz_fixa.gd")


## Caixa estática em `layer` (64 = vision_occluder; 2 = objeto móvel/porta; 1 = parede). Não colide com nada além disso.
static func add_box(container: Node3D, centre: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = centre
	body.collision_layer = layer
	body.collision_mask = 0
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	body.add_child(shape_node)
	container.add_child(body)
	return body


## Alvo perceptível com um só ponto de amostra à altura dos olhos do Observer (1,62 m), na base `at`. A distância do sensor
## ao centro é então exata (a distância horizontal). exposure ≥ 0: sonda de luz fixa com esse valor; negativo: sem sonda.
static func add_target_at_eye_height(container: Node3D, at: Vector3, exposure: float) -> PerceivableTarget:
	var target: PerceivableTarget = PerceivableTarget.new()
	target.position = at
	container.add_child(target)
	var marker: Marker3D = Marker3D.new()
	marker.position = Vector3(0.0, EYE_HEIGHT_M, 0.0)
	target.add_child(marker)
	var samples: Array[Marker3D] = [marker]
	target.sample_points = samples
	if exposure >= 0.0:
		var probe: LightExposureProbe = FixedLightScript.new() as LightExposureProbe
		probe.set("exposure_value", exposure)
		target.add_child(probe)
		target.set_light_probe(probe)
	return target


## Ponto no plano a `distance_m` do centro, com `angle_deg` a partir do −Z (o Observer olha para −Z).
static func point_at_angle(angle_deg: float, distance_m: float) -> Vector3:
	var radians: float = deg_to_rad(angle_deg)
	return Vector3(sin(radians) * distance_m, 0.0, -cos(radians) * distance_m)


## Nome legível de um Enums.EnemyState (para notas e mensagens).
static func state_name(state: int) -> String:
	match state:
		0:
			return "PATROL"
		1:
			return "SUSPICIOUS"
		2:
			return "INVESTIGATE"
		3:
			return "SEARCH"
		4:
			return "CHASE"
		5:
			return "LOST_CONTACT"
		6:
			return "RETURN"
	return "?%d" % state


## Texto dos estados visitados (nome: quadros), em ordem crescente do código do estado.
static func describe_states(seen: Dictionary) -> String:
	var keys: Array = seen.keys()
	keys.sort()
	var parts: PackedStringArray = PackedStringArray()
	for key: Variant in keys:
		parts.append("%s:%d" % [state_name(int(key)), int(seen[key])])
	return ", ".join(parts)
