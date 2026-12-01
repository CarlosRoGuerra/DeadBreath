extends RefCounted
## Fixture de F5-007a: monta a cena jogável do capítulo 1 (content/levels/ch1_slice.tscn) dentro de um nó de teste.
## Não remove nada: o jogador, o inimigo e os sistemas são os da cena. Os testes pegam os nós por nome e por grupo.
## Autor: Level Designer (F5-007a).

const SCENE_PATH: String = "res://content/levels/ch1_slice.tscn"
const CHAPTER: StringName = &"ch1_slice_teste"
const SETTLE_FRAMES: int = 12
const KITCHEN_KEY: StringName = &"pickup_chave_cozinha"
const SERVICE_KEY: StringName = &"pickup_chave_lavanderia"
const CLUE_LISTEN: StringName = &"CLUE-C1-03"
const CLUE_OVERHEARD: StringName = &"CLUE-C1-04"
const CHECKPOINT_START: StringName = &"ch1_inicio"
const FRONT_DOOR: StringName = &"door_entrada"
const ZONE_SHORT: String = "Zone_Objetivo_04_ch1_exit_house"
const ZONE_LONG: String = "Zone_Objetivo_05_ch1_exit_house"
const ZONE_EXIT: String = "Zone_Objetivo_06_ch1_exit_house"


## Abre o slice dentro de host. Devolve os nós principais (root, player, manager, wiring, slots, screen, checkpoint).
static func open(host: Node) -> Dictionary:
	GameState.set_chapter(CHAPTER)
	var root: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	host.add_child(root)
	return {
		"root": root,
		"player": root.find_child("Player", true, false) as PlayerRoot,
		"manager": root.get_node("ObjectiveManager") as ObjectiveManager,
		"wiring": root.get_node("LevelObjectiveWiring") as LevelObjectiveWiring,
		"slots": root.get_node("LevelSlots") as LevelSlots,
		"screen": root.get_node("SliceEnd") as SliceEndScreen,
		"checkpoint": root.get_node("CheckpointManager") as CheckpointManager,
	}


## Pickup vivo com o persist_id (inclui o que o checkpoint respawnou, que não está na lista do LevelSlots).
static func pickup(root: Node, persist_id: StringName) -> Pickup:
	for node: Node in root.get_tree().get_nodes_in_group(Pickup.GROUP):
		var found: Pickup = node as Pickup
		if found != null and found.persist_id == persist_id and not found.is_queued_for_deletion() \
				and root.is_ancestor_of(found):
			return found
	return null


## Interação real do jogador com o pickup (o pickup emite EventBus.item_picked e se remove).
static func take(root: Node, persist_id: StringName, actor: Node) -> bool:
	var found: Pickup = pickup(root, persist_id)
	if found == null:
		return false
	var context: InteractionContext = InteractionContext.new()
	context.actor = actor
	found.interact(context)
	return true


## Área de zona por nome (criada pelo LevelObjectiveWiring a partir do marcador).
static func zone(wiring: Node, zone_name: String) -> Area3D:
	return wiring.get_node_or_null(zone_name) as Area3D


## O jogador entra numa zona: o corpo do jogador dispara body_entered, como a física faria.
static func enter(area: Area3D, player: Node) -> void:
	if area != null:
		area.body_entered.emit(player)


static func door(root: Node, door_id: StringName) -> Door:
	for node: Node in root.find_children("*", "Door", true, false):
		var found: Door = node as Door
		if found != null and found.door_id == door_id:
			return found
	return null
