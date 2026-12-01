extends TestCase
## F5-004 (COMPONENT_CONTRACTS §11 e §12): ObjectiveManager, L2, Saveable.
## Cobre: grupo "saveable", sinais objective_changed / objective_reward_due / objectives_restored, espelho no
## EventBus.objective_updated (§16), recompensa entregue uma vez também depois de salvar e carregar, e
## save_state/load_state idempotentes. Autor: Gameplay Engineer.

var _changed: Array[StringName] = []
var _changed_status: Array[int] = []
var _rewards: Array[StringName] = []
var _restored_count: int = 0
var _bus_updates: Array[StringName] = []


func before_all() -> void:
	Settings.autosave = false


func after_all() -> void:
	Settings.autosave = true


func before_each() -> void:
	_changed.clear()
	_changed_status.clear()
	_rewards.clear()
	_restored_count = 0
	_bus_updates.clear()
	EventBus.objective_updated.connect(_on_bus_updated)


func after_each() -> void:
	if EventBus.objective_updated.is_connected(_on_bus_updated):
		EventBus.objective_updated.disconnect(_on_bus_updated)


func _on_bus_updated(objective_id: StringName, _status: Enums.ObjectiveStatus) -> void:
	_bus_updates.append(objective_id)


func _def(id: StringName, prerequisites: Array[StringName], events: Array[StringName], rewards: Array[StringName] = []) -> ObjectiveDefinition:
	var definition: ObjectiveDefinition = ObjectiveDefinition.new()
	definition.id = id
	definition.prerequisites = prerequisites
	definition.completion_events = events
	definition.reward_items = rewards
	return definition


func _manager_with(defs: Array[ObjectiveDefinition]) -> ObjectiveManager:
	var manager: ObjectiveManager = ObjectiveManager.new()
	manager.name = "Objectives"
	manager.persist_id = &"objectives"
	manager.definitions = defs
	add_child_autofree(manager)
	manager.objective_changed.connect(_on_changed)
	manager.objective_reward_due.connect(_on_reward)
	manager.objectives_restored.connect(_on_restored)
	return manager


func _on_changed(objective_id: StringName, status: Enums.ObjectiveStatus) -> void:
	_changed.append(objective_id)
	_changed_status.append(status)


func _on_reward(_objective_id: StringName, item_id: StringName) -> void:
	_rewards.append(item_id)


func _on_restored() -> void:
	_restored_count += 1


func _reward_defs() -> Array[ObjectiveDefinition]:
	var none: Array[StringName] = []
	var events: Array[StringName] = [&"ev_done"]
	var rewards: Array[StringName] = [&"item_one", &"item_two"]
	var defs: Array[ObjectiveDefinition] = [_def(&"deliver", none, events, rewards)]
	return defs


func test_manager_e_saveable_no_grupo() -> void:
	var manager: ObjectiveManager = _manager_with(_reward_defs())
	assert_true(manager.is_in_group(&"saveable"), "manager entra no grupo saveable")
	assert_eq(manager.persist_id, &"objectives", "persist_id definido")
	assert_true(manager.has_objective(&"deliver"), "objetivo do grafo presente")


func test_evento_emite_mudanca_recompensa_e_eventbus() -> void:
	var manager: ObjectiveManager = _manager_with(_reward_defs())
	var changed: Array[StringName] = manager.notify_event(&"ev_done")
	assert_eq(changed.size(), 1, "uma mudança")
	assert_eq(_changed, [&"deliver"] as Array[StringName], "objective_changed emitido para o objetivo")
	assert_eq(_changed_status, [Enums.ObjectiveStatus.COMPLETED] as Array[int], "com status COMPLETED")
	assert_eq(_rewards, [&"item_one", &"item_two"] as Array[StringName], "recompensas entregues pelo sinal")
	assert_eq(_bus_updates, [&"deliver"] as Array[StringName], "EventBus.objective_updated espelhado")


func test_recompensa_entregue_uma_vez_mesmo_com_evento_repetido() -> void:
	var manager: ObjectiveManager = _manager_with(_reward_defs())
	manager.notify_event(&"ev_done")
	manager.notify_event(&"ev_done")
	assert_eq(_rewards.size(), 2, "só as duas recompensas da única conclusão")
	assert_eq(_changed.size(), 1, "evento repetido não emite nova mudança")


func test_recompensa_nao_se_repete_depois_de_salvar_e_carregar() -> void:
	var manager: ObjectiveManager = _manager_with(_reward_defs())
	manager.notify_event(&"ev_done")
	var saved: Dictionary = manager.save_state()
	var reloaded: ObjectiveManager = _manager_with(_reward_defs())
	reloaded.load_state(saved)
	_rewards.clear()
	reloaded.notify_event(&"ev_done")
	assert_eq(_rewards.size(), 0, "carregado já concluído: nenhuma recompensa de novo")
	assert_eq(reloaded.status(&"deliver"), Enums.ObjectiveStatus.COMPLETED, "continua concluído após carregar")


func test_save_load_idempotente_e_sinal_de_restauracao() -> void:
	var manager: ObjectiveManager = _manager_with(_reward_defs())
	var saved: Dictionary = manager.save_state()
	manager.load_state(saved)
	manager.load_state(saved)
	assert_eq(manager.save_state(), saved, "save depois de load reproduz o mesmo dicionário")
	assert_eq(_restored_count, 2, "objectives_restored emitido a cada carga")


func test_save_state_guarda_progresso_parcial() -> void:
	var none: Array[StringName] = []
	var defs: Array[ObjectiveDefinition] = [
		_def(&"first", none, [&"one"] as Array[StringName]),
		_def(&"second", [&"first"] as Array[StringName], [&"two"] as Array[StringName]),
	]
	var manager: ObjectiveManager = _manager_with(defs)
	manager.notify_event(&"one")
	var saved: Dictionary = manager.save_state()
	var other: ObjectiveManager = _manager_with(defs)
	other.load_state(saved)
	assert_eq(other.status(&"first"), Enums.ObjectiveStatus.COMPLETED, "primeiro concluído restaurado")
	assert_eq(_names_of(other.active_objectives()), PackedStringArray(["second"]), "segundo ativo restaurado")
	assert_false(other.active_objectives().has(&"first"), "concluído não aparece como ativo")


func _names_of(values: Array[StringName]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for value: StringName in values:
		out.append(str(value))
	return out
