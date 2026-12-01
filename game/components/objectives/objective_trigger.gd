class_name ObjectiveTrigger
extends Node
## ObjectiveTrigger (L2, F5-004): liga uma fonte de evento ao ObjectiveManager. Três fontes:
##   - interactable_path: Interactable.interacted, quando o ator está no grupo "player";
##   - area_path: Area3D.body_entered, só para corpos no grupo "player" (a camada de física é do nível);
##   - fire(): chamada explícita, para pistas lidas e outros gatilhos que o nível dispara.
## Sem estado próprio: repetir o evento não conclui duas vezes, isso é do ObjectiveGraph.

const PLAYER_GROUP: StringName = &"player"
const LOG_CATEGORY: StringName = &"objectives"

@export var manager_path: NodePath
@export var event_id: StringName = &""
@export var interactable_path: NodePath
@export var area_path: NodePath


func _ready() -> void:
	var interactable: Interactable = get_node_or_null(interactable_path) as Interactable
	if interactable != null:
		interactable.interacted.connect(_on_interacted)
	var area: Area3D = get_node_or_null(area_path) as Area3D
	if area != null:
		area.body_entered.connect(_on_body_entered)


## Envia o evento ao manager. false se o manager ou o event_id não existem (com Log.warn).
func fire() -> bool:
	var manager: ObjectiveManager = get_node_or_null(manager_path) as ObjectiveManager
	if manager == null or event_id.is_empty():
		Log.warn(LOG_CATEGORY, "gatilho '%s' sem manager ou sem event_id" % name)
		return false
	manager.notify_event(event_id)
	return true


func _on_interacted(actor: Node) -> void:
	if actor != null and actor.is_in_group(PLAYER_GROUP):
		fire()


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group(PLAYER_GROUP):
		fire()
