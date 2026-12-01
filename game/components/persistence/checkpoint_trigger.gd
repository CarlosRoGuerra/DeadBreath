class_name CheckpointTrigger
extends Area3D
## CheckpointTrigger (L2, F5-005b): Area3D na camada 8 ("trigger") que pede ao CheckpointManager do nível para gravar o
## checkpoint quando o jogador (grupo "player", camada 3) entra. Ignora a entrada durante uma restauração e durante a
## captura (a entrada está travada). Não guarda estado: cada entrada regrava o slot do capítulo.
## O gerenciador é o do nível (um por nível); sem caminho, procura o primeiro do pai.
## Autor: Software Architect (F5-005b).

const TRIGGER_LAYER_MASK: int = 128
const PLAYER_LAYER_MASK: int = 4
const LOG_CATEGORY: StringName = &"checkpoint"

## Id do checkpoint gravado por este gatilho (aparece no slot e em checkpoint_saved).
@export var checkpoint_id: StringName = &""
## Caminho do CheckpointManager (relativo a este nó). Vazio: o primeiro CheckpointManager do pai.
@export var manager_path: NodePath = NodePath()


func _ready() -> void:
	collision_layer = TRIGGER_LAYER_MASK
	collision_mask = PLAYER_LAYER_MASK
	monitoring = true
	if checkpoint_id.is_empty():
		Log.error(LOG_CATEGORY, "CheckpointTrigger '%s' sem checkpoint_id; não grava" % name)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if checkpoint_id.is_empty() or not body.is_in_group(PlayerRoot.PLAYER_GROUP):
		return
	var player: PlayerRoot = body as PlayerRoot
	if player != null and player.is_input_locked():
		return
	var manager: CheckpointManager = _manager()
	if manager == null:
		Log.error(LOG_CATEGORY, "CheckpointTrigger '%s' sem CheckpointManager no nível" % name)
		return
	if manager.is_restoring():
		return
	manager.reach(checkpoint_id)


func _manager() -> CheckpointManager:
	if not manager_path.is_empty():
		return get_node_or_null(manager_path) as CheckpointManager
	var parent: Node = get_parent()
	if parent == null:
		return null
	for child: Node in parent.get_children():
		var manager: CheckpointManager = child as CheckpointManager
		if manager != null:
			return manager
	return null
