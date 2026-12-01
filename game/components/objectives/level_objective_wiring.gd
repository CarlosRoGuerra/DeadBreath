class_name LevelObjectiveWiring
extends Node
## LevelObjectiveWiring (L2, F5-007a): liga os marcadores de objetivo do nível (grupo objective_trigger, metadados da
## D5-06) ao ObjectiveManager. Não define objetivos (é da F5-004): só traduz fatos do mundo em eventos.
##   - trigger "pickup": o pickup de target (pelo persist_id) emite o evento de event quando é apanhado, pelo
##     EventBus.item_picked: vale também para o pickup que o checkpoint respawna (ch1_key_found_*);
##   - trigger "clue_read": a pista de target, lida, emite event (ch1_clue_c1_03_heard);
##   - trigger "event_or": a porta de unlocks (door_entrada) fica destrancada enquanto o objetivo de objective_id
##     está concluído, e trancada enquanto não está (a restauração de um checkpoint resincroniza);
##   - trigger "route_pass": zona por onde só uma rota passa; guarda a rota (short ou long) do último trecho;
##   - trigger "exit_zone": ao entrar com o objetivo liberado, emite o evento de saída da rota guardada
##     (event_short ou event_long). Quando o objetivo conclui, mostra o fim (SliceEndScreen).
## Um por nível. Depende do LevelSlots (pickups, portas e pistas já criados) e do ObjectiveManager.
## Autor: Level Designer (F5-007a).

const MARKER_GROUP: StringName = &"objective_trigger"
const PLAYER_GROUP: StringName = &"player"
const LOG_CATEGORY: StringName = &"objectives"
const TRIGGER_LAYER: int = 128
const PLAYER_LAYER: int = 4
const ROUTE_SHORT: StringName = &"short"
const ROUTE_LONG: StringName = &"long"
const ROUTE_ZONE_SIZE: Vector3 = Vector3(1.6, 2.0, 1.6)
const SLICE_END_OBJECTIVE: StringName = &"ch1_exit_house"

@export var level_path: NodePath
@export var slots_path: NodePath
@export var manager_path: NodePath
## Tela de fim (SliceEndScreen). Vazio: o fim não aparece (o objetivo conclui igual).
@export var end_screen_path: NodePath

var _last_route: StringName = &""
var _unlocks: Dictionary = {}
var _pickup_events: Dictionary = {}
var _manager: ObjectiveManager = null
var _slots: LevelSlots = null


func _ready() -> void:
	_wire.call_deferred()


## Route guardada: short, long ou vazio (nenhum trecho de rota atravessado ainda).
func last_route() -> StringName:
	return _last_route


## Quantos marcadores de objetivo foram ligados (para teste e depuração).
func wired_count() -> int:
	return _wired


var _wired: int = 0


func _wire() -> void:
	var level: Node3D = get_node_or_null(level_path) as Node3D
	_slots = get_node_or_null(slots_path) as LevelSlots
	_manager = get_node_or_null(manager_path) as ObjectiveManager
	if level == null or _slots == null or _manager == null:
		Log.error(LOG_CATEGORY, "LevelObjectiveWiring '%s' sem nível, slots ou manager" % name)
		return
	_manager.objective_changed.connect(_on_objective_changed)
	_manager.objectives_restored.connect(_sync_unlocks)
	EventBus.item_picked.connect(_on_item_picked)
	for node: Node3D in _markers(level):
		var trigger: StringName = StringName(str(node.get_meta(&"trigger", "")))
		if trigger == &"pickup":
			_wire_pickup(node)
		elif trigger == &"clue_read":
			_wire_clue(node)
		elif trigger == &"event_or":
			_unlocks[StringName(str(node.get_meta(&"objective_id", "")))] = StringName(str(node.get_meta(&"unlocks", "")))
			_wired += 1
		elif trigger == &"route_pass":
			_wire_route(node)
		elif trigger == &"exit_zone":
			_wire_exit(node)
	_sync_unlocks()


func _wire_pickup(marker: Node3D) -> void:
	var target: StringName = StringName(str(marker.get_meta(&"target", "")))
	var event: StringName = StringName(str(marker.get_meta(&"event", "")))
	for pickup: Pickup in _slots.get_pickups():
		if pickup.persist_id == target:
			_pickup_events[target] = event
			_wired += 1
			return
	Log.error(LOG_CATEGORY, "objetivo: pickup '%s' não existe no nível" % target)


func _wire_clue(marker: Node3D) -> void:
	var target: StringName = StringName(str(marker.get_meta(&"target", "")))
	var event: StringName = StringName(str(marker.get_meta(&"event", "")))
	for node: Node in get_tree().get_nodes_in_group(ClueSpot.GROUP):
		var clue: ClueSpot = node as ClueSpot
		if clue != null and clue.clue_id == target:
			clue.clue_triggered.connect(_on_clue_read.bind(event))
			_wired += 1
			return
	Log.error(LOG_CATEGORY, "objetivo: pista '%s' não existe no nível" % target)


func _wire_route(marker: Node3D) -> void:
	var route: StringName = StringName(str(marker.get_meta(&"route", "")))
	_add_zone(marker, ROUTE_ZONE_SIZE).body_entered.connect(_on_route_entered.bind(route))
	_wired += 1


func _wire_exit(marker: Node3D) -> void:
	var radius: float = float(marker.get_meta(&"radius_m", 1.2))
	var size: Vector3 = Vector3(radius * 2.0, 2.0, radius * 2.0)
	_add_zone(marker, size).body_entered.connect(_on_exit_entered.bind(marker))
	_wired += 1


func _add_zone(marker: Node3D, size: Vector3) -> Area3D:
	var area: Area3D = Area3D.new()
	area.collision_layer = TRIGGER_LAYER
	area.collision_mask = PLAYER_LAYER
	area.name = "Zone_" + String(marker.name)
	add_child(area)
	area.global_position = marker.global_position
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	area.add_child(shape)
	return area


func _on_item_picked(_item_id: StringName, quantity: int, persist_id: StringName) -> void:
	if quantity > 0 and _pickup_events.has(persist_id) and _manager != null:
		_manager.notify_event(_pickup_events[persist_id])


func _exit_tree() -> void:
	if EventBus.item_picked.is_connected(_on_item_picked):
		EventBus.item_picked.disconnect(_on_item_picked)


func _on_clue_read(event: StringName) -> void:
	if _manager != null:
		_manager.notify_event(event)


func _on_route_entered(body: Node3D, route: StringName) -> void:
	if body != null and body.is_in_group(PLAYER_GROUP):
		_last_route = route


func _on_exit_entered(body: Node3D, marker: Node3D) -> void:
	if body == null or not body.is_in_group(PLAYER_GROUP) or _manager == null:
		return
	var event_name: String = "event_short" if _last_route == ROUTE_SHORT else "event_long"
	if _last_route != ROUTE_SHORT and _last_route != ROUTE_LONG:
		Log.warn(LOG_CATEGORY, "saída sem rota conhecida; o evento de saída não é emitido")
		return
	_manager.notify_event(StringName(str(marker.get_meta(StringName(event_name), ""))))


func _on_objective_changed(objective_id: StringName, status: Enums.ObjectiveStatus) -> void:
	_sync_unlocks()
	if status != Enums.ObjectiveStatus.COMPLETED:
		return
	if objective_id == SLICE_END_OBJECTIVE:
		var screen: SliceEndScreen = get_node_or_null(end_screen_path) as SliceEndScreen
		if screen != null:
			screen.show_ending(_last_route)


## Portas do event_or: destrancada se o objetivo está concluído, trancada se não. Door.lock/unlock só mudam o estado
## (lock só com a porta fechada, unlock só trancada), então é seguro chamar a cada mudança.
func _sync_unlocks() -> void:
	if _manager == null or _slots == null:
		return
	for objective_id: StringName in _unlocks.keys():
		var door_id: StringName = _unlocks[objective_id]
		var completed: bool = _manager.status(objective_id) == Enums.ObjectiveStatus.COMPLETED
		for door: Door in _slots.get_doors():
			if door.door_id == door_id:
				if completed:
					door.unlock()
				else:
					door.lock()


func _markers(level: Node3D) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(MARKER_GROUP):
		var marker: Node3D = node as Node3D
		if marker != null and level.is_ancestor_of(marker):
			found.append(marker)
	return found
