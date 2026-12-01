extends TestCase
## F5-001 (Level Designer): estrutura do térreo do capítulo 1 (content/levels/ch1_terreo.tscn), só consultas.
## Cobre: cômodos acústicos (DATA 2.3), portas com slot e portal, links de navegação, esconderijos, recursos, pistas,
## gatilhos de objetivo, queda, rota do Observer (ordem e distância às dobradiças, MASTER/GAME-019), luz (ART_DIRECTION §3)
## e grafo acústico montado. Navegação e alcance pela malha estão em tests/property/nivel/test_ch1_navegacao.gd.
## A cena é carregada uma vez e nenhum teste a altera. Autor: Level Designer (F5-001).

const LEVEL_PATH: String = "res://content/levels/ch1_terreo.tscn"
const SPAWN_NODE: String = "PlayerSpawn"
const ROOM_GROUP: StringName = &"room_volume"
const PORTAL_GROUP: StringName = &"portal"
const DOOR_SLOT_GROUP: StringName = &"door_slot"
const HIDE_GROUP: StringName = &"hideable_slot"
const PICKUP_GROUP: StringName = &"pickup_slot"
const CLUE_GROUP: StringName = &"clue_point"
const OBJECTIVE_GROUP: StringName = &"objective_trigger"
const FALL_GROUP: StringName = &"fall_point"
const PATROL_GROUP: StringName = &"patrol_point"
const ENEMY_SLOT_GROUP: StringName = &"enemy_slot"
const EXIT_GROUP: StringName = &"exit_zone"
const TOL: float = 0.0001
const DOOR_WIDTH_M: float = 0.9
const PATROL_HINGE_MIN_M: float = 1.2
const SHADOW_PER_ROOM_MAX: int = 3
const NO_SHADOW_TOTAL_MAX: int = 6
const EXPECTED_ROOM_COUNT: int = 9
const EXPECTED_DOOR_COUNT: int = 9
const EXPECTED_PATROL_COUNT: int = 7
const EXPECTED_PICKUP_COUNT: int = 7
const EXPECTED_TRIGGER_COUNT: int = 7
const EXPECTED_HIDEABLE_COUNT: int = 3
const EXPECTED_CLUE_COUNT: int = 4
const EXPECTED_LIGHT_COUNT: int = 10

## Cômodo -> [piso de ruído em dB, barramento de reverb] (DATA 2.3, mesma convenção da sandbox).
const ROOM_ACOUSTIC: Dictionary = {
	&"quarto": [22.0, &"reverb_small"],
	&"sala": [28.0, &"reverb_small"],
	&"lavanderia": [24.0, &"reverb_small"],
	&"corredor": [22.0, &"reverb_large"],
	&"cozinha": [22.0, &"reverb_small"],
	&"banheiro": [22.0, &"reverb_small"],
	&"despensa": [22.0, &"reverb_small"],
	&"hall": [22.0, &"reverb_large"],
	&"quintal": [38.0, &""],
}
## Ponto de piso (y 0,5 m) em cada cômodo; cada um cai só no seu RoomVolume.
const FLOOR_SAMPLES: Dictionary = {
	&"quarto": Vector3(4.2, 0.5, -8.6),
	&"sala": Vector3(3.6, 0.5, -4.4),
	&"lavanderia": Vector3(2.0, 0.5, -1.5),
	&"corredor": Vector3(7.0, 0.5, -8.5),
	&"cozinha": Vector3(11.0, 0.5, -9.0),
	&"banheiro": Vector3(9.5, 0.5, -5.0),
	&"despensa": Vector3(12.5, 0.5, -5.0),
	&"hall": Vector3(11.0, 0.5, -1.2),
	&"quintal": Vector3(10.0, 0.5, 2.0),
}
## Porta -> [cômodo a, cômodo b, estado inicial]. A porta da entrada dá para o quintal.
const DOORS: Dictionary = {
	&"door_qh_corredor": [&"quarto", &"corredor", &"closed"],
	&"door_corr_cozinha": [&"corredor", &"cozinha", &"closed"],
	&"door_corr_sala": [&"corredor", &"sala", &"closed"],
	&"door_lav_hall": [&"lavanderia", &"hall", &"closed"],
	&"door_sala_lav": [&"sala", &"lavanderia", &"closed"],
	&"door_corr_hall": [&"corredor", &"hall", &"closed"],
	&"door_hall_banheiro": [&"hall", &"banheiro", &"closed"],
	&"door_coz_despensa": [&"cozinha", &"despensa", &"closed"],
	&"door_entrada": [&"hall", &"quintal", &"locked"],
}
const NAV_DOOR_COUNT: int = 8
const HIDE_TYPES: Array[StringName] = [&"wardrobe", &"under_bed", &"behind_furniture"]
const ITEM_IDS: Array[StringName] = [&"house_key", &"inhaler", &"water", &"distraction_can"]
const CLUE_IDS: Array[StringName] = [&"CLUE-C1-01", &"CLUE-C1-02", &"CLUE-C1-03", &"CLUE-C1-04"]
const FALL_HEIGHT_M: float = 0.54
const IMPACT_MIN_MS: float = 2.5
const GRAVITY_MS2: float = 9.81

var _level: Node3D = null


## Carregada uma vez para o arquivo. Remove o jogador (o PlayerRoot precisa do AcousticWorld do nível de jogo).
func before_all() -> void:
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	_level = packed.instantiate() as Node3D
	add_child(_level)
	var player: Node = _level.get_node_or_null("Player")
	if player != null:
		_level.remove_child(player)
		player.free()


func after_all() -> void:
	await release_and_flush(_level)
	_level = null


func test_nove_comodos_acusticos_com_piso_e_reverb() -> void:
	var rooms: Array[Node3D] = _in_group(ROOM_GROUP)
	assert_eq(rooms.size(), EXPECTED_ROOM_COUNT, "nove RoomVolume (oito cômodos e o quintal)")
	var seen: Dictionary = {}
	for node: Node3D in rooms:
		var room: RoomVolume = node as RoomVolume
		assert_not_null(room, "%s é RoomVolume" % node.name)
		if room == null:
			continue
		assert_true(ROOM_ACOUSTIC.has(room.room_id), "room_id conhecido: %s" % room.room_id)
		assert_false(seen.has(room.room_id), "room_id único: %s" % room.room_id)
		seen[room.room_id] = true
		if not ROOM_ACOUSTIC.has(room.room_id):
			continue
		var expected: Array = ROOM_ACOUSTIC[room.room_id]
		assert_almost_eq(room.ambient_floor_db, float(expected[0]), TOL, "piso de ruído de %s" % room.room_id)
		assert_eq(room.reverb_bus, StringName(expected[1]), "reverb de %s" % room.room_id)
	for room_id: StringName in FLOOR_SAMPLES.keys():
		var hits: Array[StringName] = []
		for node: Node3D in rooms:
			var room: RoomVolume = node as RoomVolume
			if room != null and room.bounds_world().has_point(FLOOR_SAMPLES[room_id]):
				hits.append(room.room_id)
		assert_eq(hits, [room_id] as Array[StringName], "ponto de piso de %s cai só nesse cômodo" % room_id)


func test_portas_tem_slot_portal_e_estado_inicial() -> void:
	var slots: Array[Node3D] = _in_group(DOOR_SLOT_GROUP)
	assert_eq(slots.size(), EXPECTED_DOOR_COUNT, "nove door_slot")
	var locked_ids: Array[StringName] = []
	for slot: Node3D in slots:
		var door_id: StringName = StringName(str(slot.get_meta(&"door_id")))
		assert_true(DOORS.has(door_id), "door_id conhecido: %s" % door_id)
		assert_almost_eq(float(slot.get_meta(&"opening_width_m")), DOOR_WIDTH_M, TOL, "vão de 0,9 m em %s" % door_id)
		var state: StringName = StringName(str(slot.get_meta(&"start_state")))
		if DOORS.has(door_id):
			assert_eq(state, StringName(DOORS[door_id][2]), "estado inicial de %s" % door_id)
		if state == &"locked":
			locked_ids.append(door_id)
	assert_eq(locked_ids, [&"door_entrada"] as Array[StringName], "só a porta da frente começa trancada (D5-06)")
	var portals: Array[Node3D] = _in_group(PORTAL_GROUP)
	assert_eq(portals.size(), EXPECTED_DOOR_COUNT, "um portal por porta")
	for node: Node3D in portals:
		var portal: Portal = node as Portal
		assert_not_null(portal, "%s é Portal" % node.name)
		if portal == null:
			continue
		var door_id: String = "door_" + String(portal.portal_id).trim_prefix("portal_")
		assert_true(DOORS.has(StringName(door_id)), "portal %s corresponde a uma porta" % portal.portal_id)
		if not DOORS.has(StringName(door_id)):
			continue
		var pair: Array = DOORS[StringName(door_id)]
		assert_eq(portal.room_a, StringName(pair[0]), "room_a de %s" % portal.portal_id)
		assert_eq(portal.room_b, StringName(pair[1]), "room_b de %s" % portal.portal_id)
		assert_eq(String(portal.door).get_file(), door_id, "o caminho do portal %s termina em %s" % [portal.portal_id, door_id])
		assert_not_null(portal.get_node_or_null(NodePath("../../Openings/DoorSlot_" + door_id)), "o portal %s acha o slot" % portal.portal_id)


func test_links_de_navegacao_por_porta_sem_link_na_entrada() -> void:
	var count: int = 0
	for node: Node in _level.get_node("NavLinks").get_children():
		var link: NavigationLink3D = node as NavigationLink3D
		if link == null:
			continue
		count += 1
		assert_true(link.bidirectional, "link %s é bidirecional" % link.name)
		assert_true(link.enabled, "link %s começa ligado (a trava é do EnemyDoorLinkGate)" % link.name)
		var door_id: StringName = StringName(str(link.get_meta(&"door_id")))
		assert_eq(link.name, StringName("NavLink_" + String(door_id)), "nome do link de %s" % door_id)
		assert_true(DOORS.has(door_id) and door_id != &"door_entrada", "link só nas portas internas: %s" % door_id)
	assert_eq(count, NAV_DOOR_COUNT, "um NavigationLink3D por porta interna")


func test_esconderijos_recursos_pistas_e_objetivos() -> void:
	var hides: Array[Node3D] = _in_group(HIDE_GROUP)
	assert_eq(hides.size(), EXPECTED_HIDEABLE_COUNT, "três hideable_slot (guarda-roupa, debaixo da cama, atrás de móvel)")
	var hide_ids: Array[String] = []
	for node: Node3D in hides:
		var hide_type: StringName = StringName(str(node.get_meta(&"hide_type")))
		assert_true(HIDE_TYPES.has(hide_type), "hide_type conhecido em %s: %s" % [node.name, hide_type])
		var pid: String = str(node.get_meta(&"persist_id"))
		assert_false(hide_ids.has(pid), "persist_id de esconderijo único: %s" % pid)
		hide_ids.append(pid)
		assert_eq(typeof(node.get_meta(&"approach")), TYPE_VECTOR3, "approach de %s é Vector3" % pid)
	var pickups: Array[Node3D] = _in_group(PICKUP_GROUP)
	assert_eq(pickups.size(), EXPECTED_PICKUP_COUNT, "seis pickup_slot")
	var item_count: Dictionary = {}
	for node: Node3D in pickups:
		var item_id: StringName = StringName(str(node.get_meta(&"item_id")))
		assert_true(ITEM_IDS.has(item_id), "item_id conhecido em %s: %s" % [node.name, item_id])
		item_count[item_id] = int(item_count.get(item_id, 0)) + 1
		assert_false(String(str(node.get_meta(&"persist_id"))).is_empty(), "persist_id preenchido em %s" % node.name)
	assert_eq(int(item_count.get(&"inhaler", 0)), 2, "duas bombinhas")
	assert_eq(int(item_count.get(&"water", 0)), 1, "uma água")
	assert_eq(int(item_count.get(&"distraction_can", 0)), 2, "dois objetos de distração")
	assert_eq(int(item_count.get(&"house_key", 0)), 2, "duas chaves da porta da frente (cozinha e lavanderia)")
	var clues: Array[Node3D] = _in_group(CLUE_GROUP)
	assert_eq(clues.size(), EXPECTED_CLUE_COUNT, "quatro pontos de pista")
	var clue_ids: Array[StringName] = []
	for node: Node3D in clues:
		clue_ids.append(StringName(str(node.get_meta(&"clue_id"))))
	for expected: StringName in CLUE_IDS:
		assert_true(clue_ids.has(expected), "pista %s presente" % expected)
	var triggers: Array[Node3D] = _in_group(OBJECTIVE_GROUP)
	assert_eq(triggers.size(), EXPECTED_TRIGGER_COUNT, "sete gatilhos de objetivo (IDs de content/data/objectives/ch1)")
	var by_objective: Dictionary = {}
	for node: Node3D in triggers:
		var oid: String = str(node.get_meta(&"objective_id"))
		var group: Array[Node3D] = []
		if by_objective.has(oid):
			group.assign(by_objective[oid])
		group.append(node)
		by_objective[oid] = group
	assert_eq(by_objective.size(), 3, "três objetivos: ch1_listen_message, ch1_find_key, ch1_exit_house")
	var listen: Array[Node3D] = []
	listen.assign(by_objective.get("ch1_listen_message", []))
	assert_eq(listen.size(), 1, "ch1_listen_message tem um gatilho (pista CLUE-C1-03)")
	if listen.size() == 1:
		assert_eq(str(listen[0].get_meta(&"kind")), "secondary", "ouvir a mensagem é secundário (não bloqueia)")
		assert_eq(str(listen[0].get_meta(&"event")), "ch1_clue_c1_03_heard", "evento de ouvir a mensagem")
	var find: Array[Node3D] = []
	find.assign(by_objective.get("ch1_find_key", []))
	assert_eq(find.size(), 3, "ch1_find_key: duas fontes de chave e o gatilho que abre a porta da frente")
	var key_events: Array[String] = []
	var opener: Node3D = null
	for node: Node3D in find:
		if str(node.get_meta(&"trigger")) == "pickup":
			key_events.append(str(node.get_meta(&"event")))
		else:
			opener = node
	assert_true(key_events.has("ch1_key_found_kitchen") and key_events.has("ch1_key_found_service"), "as duas chaves emitem seus eventos")
	assert_eq(str(opener.get_meta(&"events")) if opener != null else "", "ch1_key_found_kitchen,ch1_key_found_service", "o gatilho de abertura usa os dois eventos (OR)")
	assert_eq(str(opener.get_meta(&"unlocks")) if opener != null else "", "door_entrada", "ch1_find_key abre a porta da frente")
	var exit_group: Array[Node3D] = []
	exit_group.assign(by_objective.get("ch1_exit_house", []))
	assert_eq(exit_group.size(), 3, "ch1_exit_house: duas passagens de rota e a zona de saída")
	var routes: Array[String] = []
	var exit_zone: Node3D = null
	for node: Node3D in exit_group:
		if str(node.get_meta(&"trigger")) == "route_pass":
			routes.append(str(node.get_meta(&"route")))
		else:
			exit_zone = node
	assert_true(routes.has("short") and routes.has("long"), "há passagem de rota curta e de rota longa")
	if exit_zone != null:
		assert_eq(str(exit_zone.get_meta(&"requires")), "ch1_find_key", "a saída exige ch1_find_key")
		assert_eq(str(exit_zone.get_meta(&"event_short")), "ch1_exit_reached_short_route", "evento de saída pela rota curta")
		assert_eq(str(exit_zone.get_meta(&"event_long")), "ch1_exit_reached_long_route", "evento de saída pela rota longa")
	var exits: Array[Node3D] = _in_group(EXIT_GROUP)
	assert_eq(exits.size(), 1, "uma zona de saída")
	if not exits.is_empty():
		assert_almost_eq(float(exits[0].get_meta(&"radius_m")), 1.2, TOL, "raio da saída")
	var falls: Array[Node3D] = _in_group(FALL_GROUP)
	assert_eq(falls.size(), 1, "um ponto de queda")
	if not falls.is_empty():
		var height: float = float(falls[0].get_meta(&"height_m"))
		assert_almost_eq(height, FALL_HEIGHT_M, TOL, "altura da queda")
		var impact: float = sqrt(2.0 * GRAVITY_MS2 * height)
		assert_true(impact > IMPACT_MIN_MS, "impacto de %.2f m/s acima de 2,5 m/s (GAME-011)" % impact)
	assert_not_null(_level.get_node_or_null(SPAWN_NODE), "marcador PlayerSpawn existe")
	var spawns: Array[Node3D] = _in_group(ENEMY_SLOT_GROUP)
	assert_eq(spawns.size(), 1, "um enemy_slot (o Observer)")
	if not spawns.is_empty():
		assert_eq(StringName(str(spawns[0].get_meta(&"enemy_id"))), &"observer", "enemy_id observer")


func test_persist_id_unicos_nos_recursos_e_esconderijos() -> void:
	var ids: Array[String] = []
	for group: StringName in [PICKUP_GROUP, HIDE_GROUP]:
		for node: Node3D in _in_group(group):
			var pid: String = str(node.get_meta(&"persist_id"))
			assert_false(ids.has(pid), "persist_id único: %s" % pid)
			ids.append(pid)
	assert_eq(ids.size(), EXPECTED_PICKUP_COUNT + EXPECTED_HIDEABLE_COUNT, "todos os persist_id listados")


func test_rota_do_observer_ordem_e_distancia_das_dobradicas() -> void:
	var points: Array[Node3D] = _in_group(PATROL_GROUP)
	assert_eq(points.size(), EXPECTED_PATROL_COUNT, "rota do Observer com sete pontos")
	var orders: Array[int] = []
	var rooms: Array[StringName] = []
	for point: Node3D in points:
		assert_eq(StringName(str(point.get_meta(&"route_id"))), &"observer", "route_id em %s" % point.name)
		orders.append(int(point.get_meta(&"order")))
		var room: StringName = StringName(str(point.get_meta(&"room")))
		if not rooms.has(room):
			rooms.append(room)
		assert_true(room != &"quarto", "a rota não entra no quarto trancado: %s" % point.name)
	orders.sort()
	for index: int in range(orders.size()):
		assert_eq(orders[index], index, "ordem contínua a partir de 0")
	assert_true(rooms.size() >= 4, "a rota passa por pelo menos quatro cômodos (%d)" % rooms.size())
	var hinges: Array[Vector3] = []
	for slot: Node3D in _in_group(DOOR_SLOT_GROUP):
		var half: float = float(slot.get_meta(&"opening_width_m")) / 2.0
		hinges.append(slot.global_transform * Vector3(0.0, 0.0, -half))
	for point: Node3D in points:
		var flat: Vector3 = Vector3(point.global_position.x, 0.0, point.global_position.z)
		for hinge: Vector3 in hinges:
			var dist: float = flat.distance_to(Vector3(hinge.x, 0.0, hinge.z))
			assert_true(dist >= PATROL_HINGE_MIN_M, "%s a %.2f m de uma dobradiça (mínimo 1,2 m; GAME-019)" % [point.name, dist])


func test_luz_regras_de_art_direction_3() -> void:
	var omni_count: int = 0
	var no_shadow: int = 0
	var shadows_by_room: Dictionary = {}
	var lights_by_room: Dictionary = {}
	for node: Node in _level.get_node("Lights").get_children():
		var light: Light3D = node as Light3D
		if light == null:
			continue
		omni_count += 1
		if light.name == &"Lua_janela_lavanderia":
			# Luz de lua: a fonte fica fora da casa (pela janela) e o alvo cai no piso da lavanderia.
			assert_eq(_room_containing(light.global_position), &"", "a luz de lua vem de fora da casa")
			var spot: SpotLight3D = light as SpotLight3D
			var reach: float = light.global_position.distance_to(Vector3(2.75, 0.0, -1.0))
			var target: Vector3 = light.global_position + (-light.global_transform.basis.z) * reach
			assert_eq(_room_containing(Vector3(target.x, 0.5, target.z)), &"lavanderia", "o alvo da luz de lua está no piso da lavanderia")
			assert_true(spot != null and spot.shadow_enabled, "a luz de lua tem sombra (a parede bloqueia o resto)")
			lights_by_room[&"lavanderia"] = int(lights_by_room.get(&"lavanderia", 0)) + 1
			shadows_by_room[&"lavanderia"] = int(shadows_by_room.get(&"lavanderia", 0)) + 1
			continue
		var room_id: StringName = _room_containing(light.global_position)
		assert_true(room_id != &"", "%s está dentro de um cômodo" % light.name)
		lights_by_room[room_id] = int(lights_by_room.get(room_id, 0)) + 1
		if light.shadow_enabled:
			shadows_by_room[room_id] = int(shadows_by_room.get(room_id, 0)) + 1
		else:
			no_shadow += 1
		assert_true(light.light_energy > 0.0, "%s tem energia positiva" % light.name)
	assert_eq(omni_count, EXPECTED_LIGHT_COUNT, "dez luzes: nove por cômodo e a luz de lua da janela da lavanderia")
	assert_true(no_shadow <= NO_SHADOW_TOTAL_MAX, "luzes sem sombra no máximo %d (%d)" % [NO_SHADOW_TOTAL_MAX, no_shadow])
	for room_id: StringName in ROOM_ACOUSTIC.keys():
		assert_true(int(lights_by_room.get(room_id, 0)) >= 1, "o cômodo %s tem uma luz" % room_id)
		assert_true(int(shadows_by_room.get(room_id, 0)) <= SHADOW_PER_ROOM_MAX, "no máximo %d sombras em %s" % [SHADOW_PER_ROOM_MAX, room_id])


func test_grafo_acustico_montado_com_salas_e_portais() -> void:
	# Cópia própria do nível, com LevelSlots (as Door existem) e AcousticWorld: como a cena jogável monta.
	# O AcousticWorld lê os cômodos do próprio pai: fica num nó à parte, para não somar os do nível compartilhado.
	var holder: Node3D = Node3D.new()
	add_child(holder)
	var own: Node3D = (load(LEVEL_PATH) as PackedScene).instantiate() as Node3D
	holder.add_child(own)
	var player: Node = own.get_node_or_null("Player")
	if player != null:
		own.remove_child(player)
		player.free()
	var slots: LevelSlots = LevelSlots.new()
	slots.level_path = NodePath("../" + String(own.name))
	holder.add_child(slots)
	var world: AcousticWorld = AcousticWorld.new()
	holder.add_child(world)
	world.rebuild_graph()
	assert_true(world.has_geometry(), "o grafo acústico tem geometria do nível")
	var graph: AcousticGraph = world.get_graph()
	for room_id: StringName in FLOOR_SAMPLES.keys():
		var sample: Vector3 = FLOOR_SAMPLES[room_id]
		var expected_db: float = float(ROOM_ACOUSTIC[room_id][0])
		assert_eq(graph.room_at(sample), room_id, "room_at do ponto de piso de %s" % room_id)
		assert_almost_eq(graph.ambient_floor_at(sample), expected_db, TOL, "piso de ruído no grafo de %s" % room_id)
	for door_id: StringName in DOORS.keys():
		var portal_id: StringName = StringName("portal_" + String(door_id).trim_prefix("door_"))
		assert_false(graph.is_portal_open(portal_id), "portal %s fechado: a porta começa fechada ou trancada" % portal_id)
	assert_eq(slots.get_doors().size(), EXPECTED_DOOR_COUNT, "o LevelSlots cria as nove portas")
	await release_and_flush(holder)


func _in_group(group: StringName) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var pending: Array[Node] = [_level]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is Node3D and (group == &"" or node.is_in_group(group)):
			found.append(node as Node3D)
		for child: Node in node.get_children():
			pending.append(child)
	return found


func _room_containing(point: Vector3) -> StringName:
	for node: Node3D in _in_group(ROOM_GROUP):
		var room: RoomVolume = node as RoomVolume
		if room != null and room.bounds_world().has_point(point):
			return room.room_id
	return &""
