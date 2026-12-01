extends TestCase
## SaveableRegistry (F5-005a; COMPONENT_CONTRACTS §12, SYSTEM_ARCHITECTURE §14): varredura do grupo "saveable" no escopo,
## persist_id vazio ou repetido fora do snapshot, ordem estável, ida e volta e exclusões. Autor: Director (Software Architect).

const FakeSaveable := preload("res://tests/integration/persistence/fixtures/fake_saveable.gd")


func _saveable(parent: Node, persist_id: StringName, value: float) -> Node:
	var node: Node = FakeSaveable.new()
	node.set(&"persist_id", persist_id)
	node.set(&"value", value)
	parent.add_child(node)
	return node


func _level() -> Node:
	var level: Node = Node.new()
	add_child_autofree(level)
	return level


func test_coleta_ordenada_e_so_dentro_do_escopo() -> void:
	var level: Node = _level()
	_saveable(level, &"door_b", 2.0)
	_saveable(level, &"door_a", 1.0)
	var other: Node = _level()
	_saveable(other, &"outside", 9.0)
	var ids: Array[StringName] = []
	for node: Node in SaveableRegistry.collect(level):
		ids.append(SaveableRegistry.persist_id_of(node))
	assert_eq(ids, [&"door_a", &"door_b"] as Array[StringName], "ordenados por persist_id, só do escopo")


func test_ida_e_volta_e_exclusao() -> void:
	var level: Node = _level()
	var a: Node = _saveable(level, &"light_hall", 0.25)
	var b: Node = _saveable(level, &"inventory", 3.0)
	var exclude: Array[StringName] = [&"inventory"]
	var states: Dictionary = SaveableRegistry.save_all(level, exclude)
	assert_eq(states.keys(), [&"light_hall"], "o excluído não entra")
	a.set(&"value", 99.0)
	b.set(&"value", 99.0)
	assert_eq(SaveableRegistry.load_all(level, states, exclude), 1, "aplica um")
	assert_eq(float(a.get(&"value")), 0.25, "valor restaurado")
	assert_eq(float(b.get(&"value")), 99.0, "o excluído não é tocado")


func test_persist_id_vazio_ou_repetido_fica_de_fora() -> void:
	var level: Node = _level()
	_saveable(level, &"", 1.0)
	_saveable(level, &"prop_box", 2.0)
	_saveable(level, &"prop_box", 3.0)
	_saveable(level, &"prop_ok", 4.0)
	var states: Dictionary = SaveableRegistry.save_all(level)
	assert_eq(states.keys(), [&"prop_ok"], "vazio e repetidos ficam de fora; o válido entra")


func test_no_sem_os_metodos_fica_de_fora() -> void:
	var level: Node = _level()
	var plain: Node = Node.new()
	plain.add_to_group(&"saveable")
	level.add_child(plain)
	_saveable(level, &"valid", 1.0)
	assert_eq(SaveableRegistry.collect(level).size(), 1, "nó sem save_state/load_state não é Saveable")


func test_saveable_sem_estado_salvo_fica_como_esta() -> void:
	var level: Node = _level()
	var known: Node = _saveable(level, &"known", 1.0)
	var fresh: Node = _saveable(level, &"fresh", 5.0)
	assert_eq(SaveableRegistry.load_all(level, {&"known": {"value": 7.0}}), 1, "só o que tem estado")
	assert_eq(float(known.get(&"value")), 7.0, "restaurado")
	assert_eq(float(fresh.get(&"value")), 5.0, "sem estado: igual")
	assert_eq(int(fresh.get(&"loads")), 0, "load_state não é chamado sem estado")
