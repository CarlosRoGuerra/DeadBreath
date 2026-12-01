class_name ObjectiveGraph
extends RefCounted
## ObjectiveGraph (L1, COMPONENT_CONTRACTS §11, F5-004): grafo de objetivos, sem Node (ARC-03).
## Regras (TEST_PLAN OBJ-01..03):
##   - um objetivo é ACTIVE quando todos os seus prerequisites estão COMPLETED (AND); senão LOCKED;
##   - conclui com QUALQUER um dos completion_events (OR), e só quando está ACTIVE;
##   - evento que chega com o objetivo LOCKED ou já COMPLETED não tem efeito e não fica guardado;
##   - reward_items são entregues uma vez: take_rewards() devolve a lista só na primeira chamada.
## Limite do contrato atual (DATA_STRUCTURES §4): os pré-requisitos são do objetivo inteiro, não de cada
## condição de conclusão. Proposta de extensão no relatório F5-004.
## FAILED existe no enum, mas nenhuma transição o produz ainda (o slice não tem falha de objetivo).
## Estado serializado: {"status": {id: "ACTIVE", ...}, "rewarded": [id, ...]}. Nomes do enum, não inteiros.
## Invariante: ACTIVE <=> prerequisites todos COMPLETED, para objetivos que não estão COMPLETED nem FAILED.

const UNKNOWN_STATUS: int = -1
const CYCLE_VISITING: int = 1
const CYCLE_DONE: int = 2

var _ids: Array[StringName] = []
var _definitions: Dictionary = {}
var _status: Dictionary = {}
var _rewarded: Dictionary = {}
var _problems: PackedStringArray = PackedStringArray()
var _load_problems: PackedStringArray = PackedStringArray()


func _init(definitions: Array[ObjectiveDefinition]) -> void:
	_problems = ObjectiveGraph.validate(definitions)
	for definition: ObjectiveDefinition in definitions:
		if definition == null or definition.id.is_empty() or _definitions.has(definition.id):
			continue
		_definitions[definition.id] = definition
		_ids.append(definition.id)
	for id: StringName in _ids:
		_status[id] = Enums.ObjectiveStatus.LOCKED
	_normalize()


## Lista de problemas da definição (vazia = válida). Não impede o grafo de existir: id repetido e
## definição nula são ignorados; pré-requisito desconhecido ou ciclo deixam o objetivo LOCKED para sempre.
static func validate(definitions: Array[ObjectiveDefinition]) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var by_id: Dictionary = {}
	for definition: ObjectiveDefinition in definitions:
		if definition == null:
			problems.append("definicao nula")
		elif definition.id.is_empty():
			problems.append("objetivo sem id")
		elif by_id.has(definition.id):
			problems.append("id repetido: %s" % definition.id)
		else:
			by_id[definition.id] = definition
	for id: StringName in by_id.keys():
		var definition: ObjectiveDefinition = by_id[id]
		if definition.completion_events.is_empty():
			problems.append("%s sem evento de conclusao (nunca conclui)" % id)
		for prerequisite: StringName in definition.prerequisites:
			if not by_id.has(prerequisite):
				problems.append("%s: pre-requisito desconhecido %s" % [id, prerequisite])
	var state: Dictionary = {}
	for id: StringName in by_id.keys():
		if ObjectiveGraph._reaches_cycle(id, by_id, state):
			problems.append("%s: ciclo de pre-requisitos" % id)
	return problems


func problems() -> PackedStringArray:
	return _problems


## Problemas encontrados no último from_dict (id desconhecido, status inválido). Vazia = carga limpa.
func last_load_problems() -> PackedStringArray:
	return _load_problems


func has_objective(objective_id: StringName) -> bool:
	return _definitions.has(objective_id)


func ids() -> Array[StringName]:
	return _ids.duplicate()


## Tipo do objetivo (main ou secondary), ou &"" se não existe.
func kind(objective_id: StringName) -> StringName:
	if not _definitions.has(objective_id):
		return &""
	var definition: ObjectiveDefinition = _definitions[objective_id]
	return definition.kind


## Status do objetivo. Id desconhecido devolve LOCKED (use has_objective para distinguir).
func status(objective_id: StringName) -> Enums.ObjectiveStatus:
	return _status_of(objective_id) as Enums.ObjectiveStatus


## Recebe um evento. Devolve os ids cujo status mudou (conclusões e desbloqueios), na ordem das definições.
## Evento vazio ou sem efeito devolve lista vazia.
func notify(event_id: StringName) -> Array[StringName]:
	var changed: Array[StringName] = []
	if event_id.is_empty():
		return changed
	for id: StringName in _ids:
		if _status_of(id) != Enums.ObjectiveStatus.ACTIVE:
			continue
		var definition: ObjectiveDefinition = _definitions[id]
		if definition.completion_events.has(event_id):
			_status[id] = Enums.ObjectiveStatus.COMPLETED
			changed.append(id)
	changed.append_array(_normalize())
	return changed


## Ids ACTIVE, na ordem das definições. Objetivo LOCKED não aparece.
func active_objectives() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _ids:
		if _status_of(id) == Enums.ObjectiveStatus.ACTIVE:
			out.append(id)
	return out


## Recompensas do objetivo concluído, na primeira chamada depois da conclusão. Depois: lista vazia.
## Objetivo que não está COMPLETED não entrega nada e não marca como entregue.
func take_rewards(objective_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if _status_of(objective_id) != Enums.ObjectiveStatus.COMPLETED or _rewarded.has(objective_id):
		return out
	_rewarded[objective_id] = true
	var definition: ObjectiveDefinition = _definitions[objective_id]
	for item_id: StringName in definition.reward_items:
		out.append(item_id)
	return out


func to_dict() -> Dictionary:
	var statuses: Dictionary = {}
	for id: StringName in _ids:
		statuses[str(id)] = _status_name(_status_of(id))
	var rewarded: Array[String] = []
	for id: StringName in _ids:
		if _rewarded.has(id):
			rewarded.append(str(id))
	return {"status": statuses, "rewarded": rewarded}


## Carrega o estado. Idempotente: from_dict(to_dict()) deixa o mesmo estado. Id desconhecido e status
## inválido são ignorados e anotados em last_load_problems(). Objetivos ausentes do dado ficam no
## estado inicial. Depois da carga, ACTIVE/LOCKED são recalculados pelos pré-requisitos.
func from_dict(data: Dictionary) -> void:
	_load_problems = PackedStringArray()
	_rewarded = {}
	_status = {}
	for id: StringName in _ids:
		_status[id] = Enums.ObjectiveStatus.LOCKED
	var statuses: Dictionary = {}
	if data.has("status"):
		statuses = data["status"]
	for key: Variant in statuses.keys():
		var id: StringName = StringName(str(key))
		if not _definitions.has(id):
			_load_problems.append("objetivo desconhecido ignorado: %s" % id)
			continue
		var code: int = _status_code(str(statuses[key]))
		if code == UNKNOWN_STATUS:
			_load_problems.append("status invalido para %s: %s" % [id, str(statuses[key])])
			continue
		_status[id] = code
	var rewarded: Array = []
	if data.has("rewarded"):
		rewarded = data["rewarded"]
	for value: Variant in rewarded:
		var id: StringName = StringName(str(value))
		if _definitions.has(id):
			_rewarded[id] = true
		else:
			_load_problems.append("recompensa de objetivo desconhecido ignorada: %s" % id)
	_normalize()


func _status_of(objective_id: StringName) -> int:
	return int(_status.get(objective_id, Enums.ObjectiveStatus.LOCKED))


func _prerequisites_done(definition: ObjectiveDefinition) -> bool:
	for prerequisite: StringName in definition.prerequisites:
		if _status_of(prerequisite) != Enums.ObjectiveStatus.COMPLETED:
			return false
	return true


## Põe ACTIVE ou LOCKED conforme os pré-requisitos, sem mexer em COMPLETED nem FAILED.
## Devolve os ids que mudaram. Não cria COMPLETED: só notify conclui.
func _normalize() -> Array[StringName]:
	var changed: Array[StringName] = []
	for id: StringName in _ids:
		var current: int = _status_of(id)
		if current == Enums.ObjectiveStatus.COMPLETED or current == Enums.ObjectiveStatus.FAILED:
			continue
		var definition: ObjectiveDefinition = _definitions[id]
		var wanted: int = Enums.ObjectiveStatus.ACTIVE if _prerequisites_done(definition) else Enums.ObjectiveStatus.LOCKED
		if wanted != current:
			_status[id] = wanted
			changed.append(id)
	return changed


static func _reaches_cycle(id: StringName, by_id: Dictionary, state: Dictionary) -> bool:
	var current: int = int(state.get(id, 0))
	if current == CYCLE_VISITING:
		return true
	if current == CYCLE_DONE:
		return false
	state[id] = CYCLE_VISITING
	var definition: ObjectiveDefinition = by_id[id]
	for prerequisite: StringName in definition.prerequisites:
		if by_id.has(prerequisite) and ObjectiveGraph._reaches_cycle(prerequisite, by_id, state):
			return true
	state[id] = CYCLE_DONE
	return false


static func _status_name(code: int) -> String:
	match code:
		Enums.ObjectiveStatus.LOCKED:
			return "LOCKED"
		Enums.ObjectiveStatus.ACTIVE:
			return "ACTIVE"
		Enums.ObjectiveStatus.COMPLETED:
			return "COMPLETED"
		Enums.ObjectiveStatus.FAILED:
			return "FAILED"
	return ""


static func _status_code(status_name: String) -> int:
	match status_name:
		"LOCKED":
			return Enums.ObjectiveStatus.LOCKED
		"ACTIVE":
			return Enums.ObjectiveStatus.ACTIVE
		"COMPLETED":
			return Enums.ObjectiveStatus.COMPLETED
		"FAILED":
			return Enums.ObjectiveStatus.FAILED
	return UNKNOWN_STATUS
