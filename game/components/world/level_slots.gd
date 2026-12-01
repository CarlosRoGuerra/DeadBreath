class_name LevelSlots
extends Node
## LevelSlots (L2, Project Director, integração F1-009; F5-007a): instancia portas, pickups, esconderijos, pistas e (se
## spawn_enemies) inimigos nos marcadores que o Level Designer deixa no nível. Assim a cena do nível (gerada por
## ferramenta) não precisa conhecer as cenas desses componentes.
##
## Convenção dos marcadores (Marker3D):
## - grupo `door_slot`: centro do vão, 1,0 m acima do piso, +Z local ao longo da largura do vão.
##   Metadados: `door_id` (StringName), `start_state` (`closed`/`open`/`locked`), `opening_width_m` (float).
## - grupo `pickup_slot`: posição do item. Metadados: `persist_id`, `item_id` (StringName).
## - grupo `throwable_slot` (F3-004): objeto arremessável. Metadados: `throwable_id` (StringName), `size`
##   (`light`/`medium`/`heavy`). A cena do objeto vem de content/props/throwables/.
## - grupo `hideable_slot` (F5-007a): esconderijo. Metadados: `persist_id`, `hide_type` (`wardrobe`, `under_bed`,
##   `behind_furniture`). A origem do marcador é a origem do nó (a frente, onde o jogador entra). A cena vem de
##   content/hideables/. Essas cenas não trazem o colisor de interação (camada 16): o LevelSlots põe um à frente da
##   abertura (_interaction_box), sem mexer na cena do esconderijo (F5-002).
## - grupo `enemy_slot` (F5-007a, só com spawn_enemies): inimigo. Metadados: `enemy_id`, `route_id`, `profile`.

const DOOR_SCENE: PackedScene = preload("res://components/world/door.tscn")
const PICKUP_SCENE: PackedScene = preload("res://components/world/pickup.tscn")
const THROWABLE_SCENES: Dictionary = {
	&"light": preload("res://content/props/throwables/throwable_light.tscn"),
	&"medium": preload("res://content/props/throwables/throwable_medium.tscn"),
	&"heavy": preload("res://content/props/throwables/throwable_heavy.tscn"),
}
const HIDEABLE_SCENES: Dictionary = {
	&"wardrobe": preload("res://content/hideables/hideable_wardrobe.tscn"),
	&"under_bed": preload("res://content/hideables/hideable_under_bed.tscn"),
	&"behind_furniture": preload("res://content/hideables/hideable_behind_furniture.tscn"),
}
## Colisor de interação de cada esconderijo: centro e tamanho no sistema do esconderijo (origem na frente, +Z para fora).
const HIDEABLE_INTERACT: Dictionary = {
	&"wardrobe": [Vector3(0.0, 1.0, 0.06), Vector3(2.2, 2.0, 0.12)],
	&"under_bed": [Vector3(0.0, 0.3, 0.06), Vector3(1.6, 0.6, 0.12)],
	&"behind_furniture": [Vector3(0.6, 1.0, 0.72), Vector3(1.6, 2.0, 0.12)],
}
const ENEMY_SCENES: Dictionary = {
	&"observer": preload("res://content/enemies/observer.tscn"),
}
const DEFAULT_ENEMY_PROFILE: StringName = &"observer"
const DOOR_SLOT_GROUP: StringName = &"door_slot"
const PICKUP_SLOT_GROUP: StringName = &"pickup_slot"
const THROWABLE_SLOT_GROUP: StringName = &"throwable_slot"
const HIDEABLE_SLOT_GROUP: StringName = &"hideable_slot"
const ENEMY_SLOT_GROUP: StringName = &"enemy_slot"
const DEFAULT_THROWABLE_SIZE: StringName = &"light"
const SLOT_HEIGHT_ABOVE_FLOOR_M: float = 1.0
const DEFAULT_OPENING_WIDTH_M: float = 0.9
## Largura fixa do painel de door.tscn. Vãos com outra largura geram Log.error (F1-010, R1-14).
const DOOR_PANEL_WIDTH_M: float = 0.9
const WIDTH_TOLERANCE_M: float = 0.01
const INTERACT_LAYER: int = 16
const LOG_CATEGORY: StringName = &"level"

## Nó raiz do nível que contém os marcadores.
@export var level_path: NodePath
## Cria os inimigos dos marcadores enemy_slot. Desligado por padrão: a sandbox_ia põe o Observer à mão.
@export var spawn_enemies: bool = false

var _doors: Array[Door] = []
var _pickups: Array[Pickup] = []
var _throwables: Array[Throwable] = []
var _hideables: Array[Hideable] = []
var _enemies: Array[EnemyController] = []


func _ready() -> void:
	var level: Node = get_node_or_null(level_path)
	if level == null:
		Log.error(LOG_CATEGORY, "LevelSlots sem nível válido em level_path '%s'" % level_path)
		return
	var seen_ids: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(DOOR_SLOT_GROUP):
		var slot: Marker3D = node as Marker3D
		if slot != null and level.is_ancestor_of(slot):
			_spawn_door(slot)
	for node: Node in get_tree().get_nodes_in_group(PICKUP_SLOT_GROUP):
		var slot: Marker3D = node as Marker3D
		if slot != null and level.is_ancestor_of(slot):
			_spawn_pickup(slot, seen_ids)
	for node: Node in get_tree().get_nodes_in_group(THROWABLE_SLOT_GROUP):
		var slot: Marker3D = node as Marker3D
		if slot != null and level.is_ancestor_of(slot):
			_spawn_throwable(slot)
	for node: Node in get_tree().get_nodes_in_group(HIDEABLE_SLOT_GROUP):
		var slot: Marker3D = node as Marker3D
		if slot != null and level.is_ancestor_of(slot):
			_spawn_hideable(slot)
	if spawn_enemies:
		for node: Node in get_tree().get_nodes_in_group(ENEMY_SLOT_GROUP):
			var slot: Marker3D = node as Marker3D
			if slot != null and level.is_ancestor_of(slot):
				_spawn_enemy(slot, level)


func get_throwables() -> Array[Throwable]:
	var alive: Array[Throwable] = []
	for item: Throwable in _throwables:
		if is_instance_valid(item):
			alive.append(item)
	return alive


func get_doors() -> Array[Door]:
	return _doors.duplicate()


func get_pickups() -> Array[Pickup]:
	var alive: Array[Pickup] = []
	for p: Pickup in _pickups:
		if is_instance_valid(p):
			alive.append(p)
	return alive


func get_hideables() -> Array[Hideable]:
	var alive: Array[Hideable] = []
	for h: Hideable in _hideables:
		if is_instance_valid(h):
			alive.append(h)
	return alive


func get_enemies() -> Array[EnemyController]:
	var alive: Array[EnemyController] = []
	for e: EnemyController in _enemies:
		if is_instance_valid(e):
			alive.append(e)
	return alive


func _spawn_door(slot: Marker3D) -> void:
	var door: Door = DOOR_SCENE.instantiate() as Door
	var width: float = float(slot.get_meta(&"opening_width_m", DEFAULT_OPENING_WIDTH_M))
	if absf(width - DOOR_PANEL_WIDTH_M) > WIDTH_TOLERANCE_M:
		Log.error(LOG_CATEGORY, "vão de %.2f m em %s, mas o painel da porta tem %.2f m (sobra folga ou o painel atravessa a parede)" % [width, slot.get_path(), DOOR_PANEL_WIDTH_M])
	door.name = str(slot.get_meta(&"door_id", slot.name))
	door.door_id = StringName(door.name)
	door.initial_state = _parse_state(str(slot.get_meta(&"start_state", "closed")), slot)
	# O painel cresce em +X local da porta; girar -90° em Y alinha esse eixo ao +Z do marcador.
	# A dobradiça fica na borda -Z do vão, no nível do piso.
	door.transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.0, -SLOT_HEIGHT_ABOVE_FLOOR_M, -width / 2.0))
	slot.add_child(door)
	_doors.append(door)


func _spawn_pickup(slot: Marker3D, seen_ids: Dictionary) -> void:
	var persist_id: StringName = StringName(str(slot.get_meta(&"persist_id", "")))
	if seen_ids.has(persist_id):
		Log.error(LOG_CATEGORY, "persist_id repetido no nível: '%s' (%s)" % [persist_id, slot.get_path()])
	seen_ids[persist_id] = true
	var pickup: Pickup = PICKUP_SCENE.instantiate() as Pickup
	pickup.persist_id = persist_id
	pickup.item_id = StringName(str(slot.get_meta(&"item_id", "")))
	pickup.name = String(persist_id) if not String(persist_id).is_empty() else "Pickup"
	slot.add_child(pickup)
	_pickups.append(pickup)


func _spawn_throwable(slot: Marker3D) -> void:
	var size: StringName = StringName(str(slot.get_meta(&"size", DEFAULT_THROWABLE_SIZE)))
	if not THROWABLE_SCENES.has(size):
		Log.error(LOG_CATEGORY, "tamanho de arremessável desconhecido '%s' em %s; usando light" % [size, slot.get_path()])
		size = DEFAULT_THROWABLE_SIZE
	var item: Throwable = (THROWABLE_SCENES[size] as PackedScene).instantiate() as Throwable
	item.throwable_id = StringName(str(slot.get_meta(&"throwable_id", slot.name)))
	item.name = String(item.throwable_id)
	slot.add_child(item)
	_throwables.append(item)


## Esconderijo: a cena do tipo, na origem do marcador (a frente). O colisor de interação vai como filho do próprio nó.
func _spawn_hideable(slot: Marker3D) -> void:
	var hide_type: StringName = StringName(str(slot.get_meta(&"hide_type", "")))
	if not HIDEABLE_SCENES.has(hide_type):
		Log.error(LOG_CATEGORY, "esconderijo em %s com hide_type desconhecido '%s'" % [slot.get_path(), hide_type])
		return
	var hideable: Hideable = (HIDEABLE_SCENES[hide_type] as PackedScene).instantiate() as Hideable
	hideable.hide_type = hide_type
	hideable.persist_id = StringName(str(slot.get_meta(&"persist_id", "")))
	hideable.name = String(hideable.persist_id) if not String(hideable.persist_id).is_empty() else "Hideable"
	slot.add_child(hideable)
	hideable.add_child(_interaction_box(hide_type))
	_hideables.append(hideable)


## Colisor de interação (camada 16) à frente da abertura do esconderijo, para o raio de interação achar o alvo.
func _interaction_box(hide_type: StringName) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "InteractBody"
	body.collision_layer = INTERACT_LAYER
	body.collision_mask = 0
	var spec: Array = HIDEABLE_INTERACT[hide_type]
	body.position = spec[0] as Vector3
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = spec[1] as Vector3
	shape.shape = box
	body.add_child(shape)
	return body


## Inimigo: a cena do perfil, com enemy_id e route_id do marcador, na transformação do marcador. Vai como filho do NÍVEL
## (não do marcador): o EnemyController acha a rota e as portas pelo pai (o escopo), e as rondas estão no nível.
func _spawn_enemy(slot: Marker3D, level: Node) -> void:
	var profile: StringName = StringName(str(slot.get_meta(&"profile", DEFAULT_ENEMY_PROFILE)))
	if not ENEMY_SCENES.has(profile):
		Log.error(LOG_CATEGORY, "inimigo com perfil desconhecido '%s' em %s" % [profile, slot.get_path()])
		return
	var enemy: EnemyController = (ENEMY_SCENES[profile] as PackedScene).instantiate() as EnemyController
	enemy.enemy_id = StringName(str(slot.get_meta(&"enemy_id", profile)))
	enemy.route_id = StringName(str(slot.get_meta(&"route_id", profile)))
	enemy.name = String(enemy.enemy_id)
	level.add_child(enemy)
	enemy.global_transform = slot.global_transform
	_enemies.append(enemy)


func _parse_state(value: String, slot: Node) -> Door.State:
	match value:
		"closed":
			return Door.State.CLOSED
		"open":
			return Door.State.OPEN
		"locked":
			return Door.State.LOCKED
	Log.warn(LOG_CATEGORY, "start_state desconhecido '%s' em %s; usando closed" % [value, slot.get_path()])
	return Door.State.CLOSED
