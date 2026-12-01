extends RefCounted
## Fixture de F5-005b (persistência): a sandbox_ia com um CheckpointManager (o nível de teste; o capítulo 1 ainda está em
## ajuste), um ObjectiveManager com duas definições do capítulo 1 e a CaptureScreen que a cena já traz. Os testes chamam
## open() e depois esperam SETTLE_FRAMES quadros de física (o mapa de navegação e a posição do jogador assentam antes).
## Autor: Software Architect (F5-005b).

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const CHAPTER: StringName = &"ch1_teste"
const SETTLE_FRAMES: int = 12
const PICKUP_KITCHEN: StringName = &"pickup_inhaler_kitchen"
const PICKUP_HALL: StringName = &"pickup_water_hall"
const DOOR_ID: StringName = &"door_sala_corredor"
const FIND_KEY_PATH: String = "res://content/data/objectives/ch1/ch1_find_key.tres"
const EXIT_PATH: String = "res://content/data/objectives/ch1/ch1_exit_house.tres"
const FIND_KEY_EVENT: StringName = &"ch1_key_found_kitchen"
const EXIT_EVENT: StringName = &"ch1_exit_reached_short_route"


## Abre o nível de teste dentro de host (o nó de teste). Devolve os nós do nível.
static func open(host: Node) -> Dictionary:
	GameState.set_chapter(CHAPTER)
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	host.add_child(root)
	var manager: CheckpointManager = CheckpointManager.new()
	manager.name = "Checkpoint"
	root.add_child(manager)
	var objectives: ObjectiveManager = ObjectiveManager.new()
	objectives.name = "Objectives"
	objectives.persist_id = &"objectives_ch1"
	var definitions: Array[ObjectiveDefinition] = [
		load(FIND_KEY_PATH) as ObjectiveDefinition,
		load(EXIT_PATH) as ObjectiveDefinition,
	]
	objectives.definitions = definitions
	root.add_child(objectives)
	return {
		"root": root,
		"manager": manager,
		"objectives": objectives,
		"player": root.find_child("Player", true, false) as PlayerRoot,
		"screen": root.get_node("CaptureScreen") as CaptureScreen,
	}


static func door(root: Node, door_id: StringName) -> Door:
	for node: Node in root.find_children("*", "Door", true, false):
		var found: Door = node as Door
		if found != null and found.door_id == door_id:
			return found
	return null


static func pickup(root: Node, persist_id: StringName) -> Pickup:
	for node: Node in root.get_tree().get_nodes_in_group(Pickup.GROUP):
		var found: Pickup = node as Pickup
		if found != null and found.persist_id == persist_id and not found.is_queued_for_deletion() \
				and root.is_ancestor_of(found):
			return found
	return null


static func context(actor: Node) -> InteractionContext:
	var context: InteractionContext = InteractionContext.new()
	context.actor = actor
	context.held = false
	return context


## Quantas unidades de um item existem no inventário do jogador (doses da bombinha inclusive).
static func count(player: PlayerRoot, item_id: StringName) -> int:
	return player.get_inventory().get_count(item_id)
