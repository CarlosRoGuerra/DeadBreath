class_name SaveableRegistry
extends RefCounted
## SaveableRegistry (L2, COMPONENT_CONTRACTS §12, SYSTEM_ARCHITECTURE §8 e §14; F5-005a): varredura do papel Saveable.
## Um Saveable é um nó do grupo "saveable" com persist_id (StringName não vazio), save_state() -> Dictionary e
## load_state(data: Dictionary). O registro acha os Saveables dentro de um escopo (o nível), coleta os estados num
## dicionário { persist_id: estado } e aplica de volta.
##
## Decisões (F5-005a):
## - persist_id vazio ou repetido no escopo: Log.error e a entidade fica de fora (SYSTEM_ARCHITECTURE §14; o teste
##   ARC-02 pega o caso no conteúdo). Com repetição, nenhuma das duas é salva: não há como saber qual estado é de qual.
## - Nó do grupo sem save_state ou load_state: Log.error e fica de fora.
## - Ordem estável: os Saveables saem ordenados por persist_id, para o mesmo nível dar o mesmo dicionário.
## - Aplicar: só os persist_id presentes no estado recebem load_state. Saveable sem estado salvo fica como está e
##   registra Log.warn (entidade nova no nível depois do checkpoint).
## - exclude: persist_id que o CheckpointManager trata à parte (inventário e objetivos têm passo próprio em §12).
## Autor: Director, no papel de Software Architect (F5-005a).

const GROUP: StringName = &"saveable"
const LOG_CATEGORY: StringName = &"save"
const PERSIST_PROPERTY: StringName = &"persist_id"


## Saveables válidos dentro de scope, ordenados por persist_id. Os inválidos ficam de fora com Log.error.
static func collect(scope: Node) -> Array[Node]:
	var found: Array[Node] = []
	if scope == null or not scope.is_inside_tree():
		return found
	var by_id: Dictionary = {}
	var repeated: Dictionary = {}
	for node: Node in scope.get_tree().get_nodes_in_group(GROUP):
		if node != scope and not scope.is_ancestor_of(node):
			continue
		if not node.has_method(&"save_state") or not node.has_method(&"load_state"):
			Log.error(LOG_CATEGORY, "Saveable '%s' sem save_state/load_state; fica fora do snapshot" % [node.get_path()])
			continue
		var persist_id: StringName = persist_id_of(node)
		if persist_id == &"":
			Log.error(LOG_CATEGORY, "Saveable '%s' com persist_id vazio; fica fora do snapshot" % [node.get_path()])
			continue
		if by_id.has(persist_id):
			repeated[persist_id] = true
			continue
		by_id[persist_id] = node
	for persist_id: StringName in repeated.keys():
		Log.error(LOG_CATEGORY, "persist_id '%s' repetido no nível; nenhuma das entidades é salva" % [persist_id])
		by_id.erase(persist_id)
	var ids: Array[StringName] = []
	ids.assign(by_id.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for persist_id: StringName in ids:
		found.append(by_id[persist_id] as Node)
	return found


## { persist_id: save_state() } dos Saveables de scope, menos os de exclude.
static func save_all(scope: Node, exclude: Array[StringName] = []) -> Dictionary:
	var states: Dictionary = {}
	for node: Node in collect(scope):
		var persist_id: StringName = persist_id_of(node)
		if exclude.has(persist_id):
			continue
		var state: Variant = node.call(&"save_state")
		if typeof(state) != TYPE_DICTIONARY:
			Log.error(LOG_CATEGORY, "save_state de '%s' não devolveu Dictionary; fica fora do snapshot" % [persist_id])
			continue
		states[persist_id] = state
	return states


## Aplica load_state a cada Saveable de scope que tem estado em states (menos os de exclude). Devolve quantos.
static func load_all(scope: Node, states: Dictionary, exclude: Array[StringName] = []) -> int:
	var applied: int = 0
	for node: Node in collect(scope):
		var persist_id: StringName = persist_id_of(node)
		if exclude.has(persist_id):
			continue
		if not states.has(persist_id):
			Log.warn(LOG_CATEGORY, "Saveable '%s' sem estado no snapshot; fica como está" % [persist_id])
			continue
		var state: Variant = states[persist_id]
		if typeof(state) != TYPE_DICTIONARY:
			Log.warn(LOG_CATEGORY, "estado de '%s' não é Dictionary; fica como está" % [persist_id])
			continue
		node.call(&"load_state", state as Dictionary)
		applied += 1
	return applied


## persist_id do nó (propriedade exportada do papel Saveable); vazio se não houver.
static func persist_id_of(node: Node) -> StringName:
	if node == null or not (PERSIST_PROPERTY in node):
		return &""
	return StringName(str(node.get(PERSIST_PROPERTY)))
