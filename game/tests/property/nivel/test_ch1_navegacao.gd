extends TestCase
## F5-001 (Level Designer): navegação do térreo do capítulo 1 na malha assada (ch1_terreo_navmesh.tres), com física.
## Cobre: alcance de todos os alvos a partir do início (rotas, esconderijos, recursos, pistas, queda); as duas rotas
## do início à saída, cada uma com a outra bloqueada; a porta trancada fecha as duas; a ronda do Observer é percorrível;
## a queda tem chão abaixo e impacto acima de 2,5 m/s; ARC-02 com o LevelSlots real.
## Cada teste carrega o nível de novo (desliga links e não contamina os outros). A navegação só responde depois de
## sincronizar: wait_physics_frames antes de consultar o mapa (como em test_f4008_sandbox_ia.gd).
## A "saída" é medida no hall, na frente da porta de entrada: o quintal é exterior e não está na malha. Autor: Level
## Designer (F5-001).

const LEVEL_PATH: String = "res://content/levels/ch1_terreo.tscn"
const SETTLE_FRAMES: int = 3
const MAX_SYNC_FRAMES: int = 240
const STABLE_ITERATION: int = 2
const ARRIVE_M: float = 0.5
const TOL: float = 0.0001
const GRAVITY_MS2: float = 9.81
const IMPACT_MIN_MS: float = 2.5
const LINK_PREFIX: String = "NavLink_"
const EXIT_PROXY: Vector3 = Vector3(8.5, 0.0, -0.9)
const FALL_TOP: Vector3 = Vector3(0.75, 0.54, -4.2)
const FALL_LANDING: Vector3 = Vector3(0.75, 0.0, -3.6)
const CROSS_CORR_HALL: Vector3 = Vector3(7.0, 0.0, -3.0)
const CROSS_SALA_LAV: Vector3 = Vector3(0.8, 0.0, -3.0)
const CROSS_LAV_HALL: Vector3 = Vector3(6.0, 0.0, -1.5)
const CROSS_TOL_M: float = 0.6
const DOOR_QUARTO: StringName = &"door_qh_corredor"
const DOOR_FRONT: StringName = &"door_entrada"
const DOOR_ROUTE_A_ONLY: StringName = &"door_corr_hall"
const DOORS_ROUTE_B_ONLY: Array[StringName] = [&"door_corr_sala", &"door_sala_lav", &"door_lav_hall"]
const DOOR_ROUTE_B_KEY: StringName = &"door_sala_lav"
const ROUTE_LONGER_FACTOR: float = 1.5
const MIN_LONG_ROUTE_M: float = 22.0
const EXPECTED_PICKUP_COUNT: int = 7
const EXPECTED_DOOR_COUNT: int = 9
const EXPECTED_PERSIST_IDS: Array[String] = [
	"pickup_chave_cozinha", "pickup_chave_lavanderia", "pickup_bombinha_cozinha", "pickup_bombinha_lavanderia",
	"pickup_agua_banheiro", "pickup_distracao_sala", "pickup_distracao_hall",
	"hide_guarda_roupa_quarto", "hide_debaixo_cama_quarto", "hide_atras_estante_sala",
]

## Mundo 3D próprio por teste: sem ele, as malhas de testes anteriores se somam à deste no mapa de navegação
## compartilhado do runner (regiões sobrepostas) e os caminhos ficam errados.
func _isolated_world() -> SubViewport:
	var viewport: SubViewport = SubViewport.new()
	viewport.own_world_3d = true
	add_child_autofree(viewport)
	return viewport


## Nível carregado com o jogador removido (o PlayerRoot precisa do AcousticWorld do nível de jogo).
func _load_level() -> Node3D:
	var level: Node3D = (load(LEVEL_PATH) as PackedScene).instantiate() as Node3D
	_isolated_world().add_child(level)
	var player: Node = level.get_node_or_null("Player")
	if player != null:
		level.remove_child(player)
		player.free()
	return level


## Espera o mapa de navegação estabilizar: o iteration id avança a cada sincronização (uma por mudança de link ou de
## geometria) e só depois de parar de mudar por SETTLE_FRAMES quadros as consultas são confiáveis. Contar quadros fixos
## deu caminhos vazios ou antigos (GAME-013/GAME-018: determinismo da navegação).
func _sync(level: Node3D) -> RID:
	var map: RID = level.get_world_3d().get_navigation_map()
	var last: int = -1
	var stable: int = 0
	for _frame: int in range(MAX_SYNC_FRAMES):
		await wait_physics_frames(1)
		var now: int = NavigationServer3D.map_get_iteration_id(map)
		if now == last and now >= STABLE_ITERATION:
			stable += 1
			if stable >= SETTLE_FRAMES:
				return map
		else:
			stable = 0
		last = now
	assert_true(false, "o mapa de navegação não estabilizou em %d quadros" % MAX_SYNC_FRAMES)
	return map


func _link(level: Node3D, door_id: StringName) -> NavigationLink3D:
	return level.get_node("NavLinks/" + LINK_PREFIX + String(door_id)) as NavigationLink3D


## Muda links de porta e espera o mapa refletir a mudança: a próxima sincronização avança o iteration id; depois, estabiliza.
func _set_links(level: Node3D, door_ids: Array[StringName], enabled: bool) -> void:
	var map: RID = level.get_world_3d().get_navigation_map()
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	for door_id: StringName in door_ids:
		_link(level, door_id).enabled = enabled
	for _frame: int in range(MAX_SYNC_FRAMES):
		await wait_physics_frames(1)
		if NavigationServer3D.map_get_iteration_id(map) != before:
			break
	await _sync(level)


func _path(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(map, from, to, true)


func _length(path: PackedVector3Array) -> float:
	var total: float = 0.0
	for index: int in range(1, path.size()):
		total += path[index - 1].distance_to(path[index])
	return total


func _passes(path: PackedVector3Array, point: Vector3) -> bool:
	for p: Vector3 in path:
		if Vector2(p.x - point.x, p.z - point.z).length() <= CROSS_TOL_M:
			return true
	return false


func _reaches(path: PackedVector3Array, target: Vector3) -> bool:
	if path.size() < 2:
		return false
	var end: Vector3 = path[path.size() - 1]
	return Vector2(end.x - target.x, end.z - target.z).length() <= ARRIVE_M


func _in_group(level: Node3D, group: StringName) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var pending: Array[Node] = [level]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is Node3D and node.is_in_group(group):
			found.append(node as Node3D)
		for child: Node in node.get_children():
			pending.append(child)
	return found


func _spawn(level: Node3D) -> Vector3:
	return (level.get_node("PlayerSpawn") as Node3D).global_position


## Alvo caminhável de um marcador: o metadado approach quando existe, senão a própria posição.
func _target_of(node: Node3D) -> Vector3:
	if node.has_meta(&"approach"):
		return node.get_meta(&"approach") as Vector3
	return node.global_position


func test_todos_os_alvos_sao_alcancaveis_a_partir_do_inicio() -> void:
	var level: Node3D = _load_level()
	var map: RID = await _sync(level)
	var spawn: Vector3 = _spawn(level)
	var targets: Array[Vector3] = []
	var labels: Array[String] = []
	for group: StringName in [&"hideable_slot", &"pickup_slot", &"clue_point", &"patrol_point"]:
		for node: Node3D in _in_group(level, group):
			targets.append(_target_of(node))
			labels.append(String(group) + ":" + node.name)
	targets.append(EXIT_PROXY)
	labels.append("saida (hall, frente da entrada)")
	assert_true(targets.size() >= 20, "há alvos suficientes para o teste (%d)" % targets.size())
	for index: int in range(targets.size()):
		var path: PackedVector3Array = _path(map, spawn, targets[index])
		assert_true(_reaches(path, targets[index]), "alcançável a partir do início: %s" % labels[index])
	for node: Node3D in _in_group(level, &"fall_point"):
		var top: Vector3 = node.global_position
		var path_top: PackedVector3Array = _path(map, spawn, top)
		assert_true(_reaches(path_top, top), "o topo da queda é alcançável")
		if path_top.size() >= 2:
			assert_almost_eq(path_top[path_top.size() - 1].y, top.y, 0.1, "o caminho chega ao topo da plataforma (y)")


func test_duas_chaves_da_porta_da_frente_sao_alcancaveis_do_inicio() -> void:
	# D5-06: a porta da frente está trancada, mas as duas fontes da chave (cozinha e lavanderia) são alcançáveis do início,
	# sem passar pela porta da frente (ela não tem NavigationLink3D, a malha não sai da casa).
	var level: Node3D = _load_level()
	var map: RID = await _sync(level)
	var spawn: Vector3 = _spawn(level)
	var wanted: Array[String] = ["pickup_chave_cozinha", "pickup_chave_lavanderia"]
	var found: Array[String] = []
	for node: Node3D in _in_group(level, &"pickup_slot"):
		var pid: String = str(node.get_meta(&"persist_id"))
		if not wanted.has(pid):
			continue
		found.append(pid)
		assert_eq(str(node.get_meta(&"item_id")), "house_key", "%s é a chave da porta da frente" % pid)
		var target: Vector3 = _target_of(node)
		assert_true(_reaches(_path(map, spawn, target), target), "a chave %s é alcançável do início" % pid)
	assert_eq(found.size(), 2, "as duas chaves existem no nível")


func test_duas_rotas_do_inicio_a_saida_cada_uma_com_a_outra_bloqueada() -> void:
	var level: Node3D = _load_level()
	var map: RID = await _sync(level)
	var spawn: Vector3 = _spawn(level)
	var full: PackedVector3Array = _path(map, spawn, EXIT_PROXY)
	assert_true(_reaches(full, EXIT_PROXY), "com a porta do quarto destrancada, há caminho até a saída")
	var route_a_len: float = _length(full)
	assert_true(_passes(full, CROSS_CORR_HALL), "o caminho com tudo aberto é a rota curta (corredor -> hall)")
	# Rota A bloqueada: a rota B (sala e lavanderia) tem de ligar o início à saída.
	await _set_links(level, [DOOR_ROUTE_A_ONLY], false)
	var only_b: PackedVector3Array = _path(map, spawn, EXIT_PROXY)
	assert_true(_reaches(only_b, EXIT_PROXY), "sem a rota A, a rota B liga o início à saída")
	assert_true(_passes(only_b, CROSS_SALA_LAV), "a rota B passa pela porta sala-lavanderia")
	assert_true(_passes(only_b, CROSS_LAV_HALL), "a rota B passa pela porta lavanderia-hall")
	var route_b_len: float = _length(only_b)
	assert_true(route_b_len >= MIN_LONG_ROUTE_M, "a rota longa tem pelo menos 22 m (%.1f m)" % route_b_len)
	assert_true(route_b_len >= route_a_len * ROUTE_LONGER_FACTOR,
		"a rota B é longa: %.1f m contra %.1f m da rota A (fator %.1f)" % [route_b_len, route_a_len, ROUTE_LONGER_FACTOR])
	await _set_links(level, [DOOR_ROUTE_A_ONLY], true)
	# Rota B bloqueada (porta sala-lavanderia): a rota A tem de ligar o início à saída.
	await _set_links(level, [DOOR_ROUTE_B_KEY], false)
	var only_a: PackedVector3Array = _path(map, spawn, EXIT_PROXY)
	assert_true(_reaches(only_a, EXIT_PROXY), "sem a rota B, a rota A liga o início à saída")
	assert_true(_passes(only_a, CROSS_CORR_HALL), "a rota A passa pela porta corredor-hall")
	assert_false(_passes(only_a, CROSS_SALA_LAV), "a rota A não passa pela sala")
	await _set_links(level, [DOOR_ROUTE_B_KEY], true)
	# As duas bloqueadas: não há caminho. Sem terceira rota: o único caminho alternativo ao corredor-hall passa pela porta
	# sala-lavanderia, e o único caminho à lavanderia passa por ela (a casa não tem atalho pelo banheiro e pela despensa).
	await _set_links(level, [DOOR_ROUTE_A_ONLY, DOOR_ROUTE_B_KEY], false)
	var none: PackedVector3Array = _path(map, spawn, EXIT_PROXY)
	assert_false(_reaches(none, EXIT_PROXY), "com as duas rotas bloqueadas, a saída não é alcançável")


func test_porta_do_quarto_e_passagem_obrigatoria_das_duas_rotas() -> void:
	var level: Node3D = _load_level()
	var map: RID = await _sync(level)
	var spawn: Vector3 = _spawn(level)
	await _set_links(level, [DOOR_QUARTO], false)
	var path: PackedVector3Array = _path(map, spawn, EXIT_PROXY)
	assert_false(_reaches(path, EXIT_PROXY), "sem a passagem da porta do quarto, o início não chega ao hall")
	assert_false(_reaches(path, CROSS_CORR_HALL), "nem ao corredor")
	await _set_links(level, [DOOR_QUARTO], true)
	assert_true(_reaches(_path(map, spawn, EXIT_PROXY), EXIT_PROXY), "com a passagem religada, o hall volta a ser alcançável")


func test_ronda_do_observer_e_percorrivel_em_laço() -> void:
	var level: Node3D = _load_level()
	var map: RID = await _sync(level)
	var points: Array[Node3D] = _in_group(level, &"patrol_point")
	var ordered: Array[Vector3] = []
	ordered.resize(points.size())
	for node: Node3D in points:
		ordered[int(node.get_meta(&"order"))] = node.global_position
	for index: int in range(ordered.size()):
		var next: Vector3 = ordered[(index + 1) % ordered.size()]
		var path: PackedVector3Array = _path(map, ordered[index], next)
		assert_true(_reaches(path, next), "trecho %d -> %d da ronda é percorrível" % [index, (index + 1) % ordered.size()])
	var enemy_spawn: Vector3 = (_in_group(level, &"enemy_slot")[0]).global_position
	assert_true(_reaches(_path(map, enemy_spawn, ordered[0]), ordered[0]), "o surgimento do Observer chega ao início da ronda")


func test_queda_tem_chao_abaixo_e_impacto_acima_de_2_5_ms() -> void:
	var level: Node3D = _load_level()
	await _sync(level)
	var falls: Array[Node3D] = _in_group(level, &"fall_point")
	assert_eq(falls.size(), 1, "um ponto de queda")
	if falls.is_empty():
		return
	var height: float = float(falls[0].get_meta(&"height_m"))
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var top_hit: Vector3 = _ray_hit(space, FALL_TOP)
	var floor_hit: Vector3 = _ray_hit(space, FALL_LANDING)
	assert_almost_eq(top_hit.y, height, 0.02, "o topo da plataforma está na altura da queda")
	assert_almost_eq(floor_hit.y, 0.0, 0.02, "há piso abaixo do ponto de saída da queda")
	var drop: float = top_hit.y - floor_hit.y
	var impact: float = sqrt(2.0 * GRAVITY_MS2 * drop)
	assert_true(impact > IMPACT_MIN_MS, "impacto de %.2f m/s (queda de %.2f m) acima de 2,5 m/s (GAME-011)" % [impact, drop])


func _ray_hit(space: PhysicsDirectSpaceState3D, origin: Vector3) -> Vector3:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin + Vector3(0.0, 1.0, 0.0), origin + Vector3(0.0, -1.0, 0.0), 1)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return Vector3(origin.x, -INF, origin.z)
	return hit["position"] as Vector3


func test_arc02_persist_id_unico_com_level_slots_reais() -> void:
	var holder: Node3D = Node3D.new()
	_isolated_world().add_child(holder)
	var level: Node3D = (load(LEVEL_PATH) as PackedScene).instantiate() as Node3D
	holder.add_child(level)
	var player: Node = level.get_node_or_null("Player")
	if player != null:
		level.remove_child(player)
		player.free()
	var slots: LevelSlots = LevelSlots.new()
	slots.level_path = NodePath("../" + String(level.name))
	holder.add_child(slots)
	await wait_physics_frames(1)
	var pickups: Array[Pickup] = slots.get_pickups()
	assert_eq(pickups.size(), EXPECTED_PICKUP_COUNT, "o LevelSlots cria os seis pickups")
	var seen: Array[String] = []
	for pickup: Pickup in pickups:
		var pid: String = String(pickup.persist_id)
		assert_false(pid.is_empty(), "persist_id preenchido em %s" % pickup.name)
		assert_false(seen.has(pid), "persist_id único no nível: %s" % pid)
		seen.append(pid)
	for node: Node3D in _in_group(level, &"hideable_slot"):
		var hid: String = str(node.get_meta(&"persist_id"))
		assert_false(seen.has(hid), "esconderijo e recursos não repetem persist_id: %s" % hid)
		seen.append(hid)
	for expected: String in EXPECTED_PERSIST_IDS:
		assert_true(seen.has(expected), "persist_id esperado presente: %s" % expected)
	var doors: Array[Door] = slots.get_doors()
	assert_eq(doors.size(), EXPECTED_DOOR_COUNT, "o LevelSlots cria as nove portas")
	var door_ids: Array[StringName] = []
	for door: Door in doors:
		assert_false(door_ids.has(door.door_id), "door_id único: %s" % door.door_id)
		door_ids.append(door.door_id)
	var front: Door = null
	for door: Door in doors:
		if door.door_id == DOOR_FRONT:
			front = door
	assert_not_null(front, "a porta da frente existe")
	if front != null:
		assert_eq(front.get_state(), Door.State.LOCKED, "a porta da frente nasce trancada (D5-06)")
		front.unlock()
		await wait_physics_frames(1)
		assert_eq(front.get_state(), Door.State.CLOSED, "destrancada por ch1_find_key, a porta da frente fica fechada e pode abrir")
	var quarto: Door = null
	for door: Door in doors:
		if door.door_id == DOOR_QUARTO:
			quarto = door
	assert_not_null(quarto, "a porta do quarto existe")
	if quarto != null:
		assert_eq(quarto.get_state(), Door.State.CLOSED, "a porta do quarto começa destrancada (D5-06)")
