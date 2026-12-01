class_name ObjectiveManager
extends Node
## ObjectiveManager (L2, COMPONENT_CONTRACTS §11 e §12, F5-004). Segura o ObjectiveGraph (L1), recebe eventos
## por id (ObjectiveTrigger, ou o próprio nível) e publica:
##   - objective_changed(id, status): cada objetivo que mudou (conclusão ou desbloqueio);
##   - objective_reward_due(id, item_id): uma vez por recompensa, quando o objetivo conclui;
##   - EventBus.objective_updated(id, status), do catálogo §16 (emissor: ObjectiveManager).
## Não chama o inventário: quem entrega o item é quem escuta objective_reward_due (o inventário está sendo refeito).
## Saveable (§12): grupo "saveable", persist_id, save_state() e load_state(). O estado é ObjectiveGraph.to_dict().

const GROUP: StringName = &"saveable"
const LOG_CATEGORY: StringName = &"objectives"

signal objective_changed(objective_id: StringName, status: Enums.ObjectiveStatus)
signal objective_reward_due(objective_id: StringName, item_id: StringName)
signal objectives_restored()

@export var persist_id: StringName = &""
@export var definitions: Array[ObjectiveDefinition] = []

var _graph: ObjectiveGraph = null


func _ready() -> void:
	add_to_group(GROUP)
	if persist_id.is_empty():
		Log.error(LOG_CATEGORY, "ObjectiveManager '%s' sem persist_id; o progresso não é salvo" % name)
	_ensure_graph()


## Recebe um evento e devolve os ids que mudaram. Evento repetido ou sem efeito devolve lista vazia.
func notify_event(event_id: StringName) -> Array[StringName]:
	var graph: ObjectiveGraph = _ensure_graph()
	var changed: Array[StringName] = graph.notify(event_id)
	for objective_id: StringName in changed:
		var current: Enums.ObjectiveStatus = graph.status(objective_id)
		objective_changed.emit(objective_id, current)
		EventBus.objective_updated.emit(objective_id, current)
		if current == Enums.ObjectiveStatus.COMPLETED:
			for item_id: StringName in graph.take_rewards(objective_id):
				objective_reward_due.emit(objective_id, item_id)
	return changed


func status(objective_id: StringName) -> Enums.ObjectiveStatus:
	return _ensure_graph().status(objective_id)


func active_objectives() -> Array[StringName]:
	return _ensure_graph().active_objectives()


func kind_of(objective_id: StringName) -> StringName:
	return _ensure_graph().kind(objective_id)


func has_objective(objective_id: StringName) -> bool:
	return _ensure_graph().has_objective(objective_id)


## Saveable (§12): estado a ser guardado pelo CheckpointManager.
func save_state() -> Dictionary:
	return _ensure_graph().to_dict()


## Saveable (§12): restaura o estado. Problemas da carga viram Log.warn; a restauração segue.
func load_state(data: Dictionary) -> void:
	var graph: ObjectiveGraph = _ensure_graph()
	graph.from_dict(data)
	for problem: String in graph.last_load_problems():
		Log.warn(LOG_CATEGORY, "'%s' carregou com problema: %s" % [name, problem])
	objectives_restored.emit()


func _ensure_graph() -> ObjectiveGraph:
	if _graph == null:
		for problem: String in ObjectiveGraph.validate(definitions):
			Log.error(LOG_CATEGORY, "objetivo inválido em '%s': %s" % [name, problem])
		_graph = ObjectiveGraph.new(definitions)
	return _graph
