extends TestCase
## F5-004 (COMPONENT_CONTRACTS §11, TEST_PLAN OBJ-01..03): ObjectiveGraph, L1, sem Node.
## Cobre: pré-requisito (AND), rotas alternativas (OR), recompensa uma vez, evento repetido, evento antes do
## pré-requisito, objetivo bloqueado fora de active_objectives, to_dict/from_dict idempotente e validação.
## Autor: Gameplay Engineer.


func _def(id: StringName, prerequisites: Array[StringName], events: Array[StringName], rewards: Array[StringName] = [], kind: StringName = &"main") -> ObjectiveDefinition:
	var definition: ObjectiveDefinition = ObjectiveDefinition.new()
	definition.id = id
	definition.kind = kind
	definition.prerequisites = prerequisites
	definition.completion_events = events
	definition.reward_items = rewards
	return definition


func _names(values: Array[StringName]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for value: StringName in values:
		out.append(str(value))
	return out


func _chain_defs() -> Array[ObjectiveDefinition]:
	# B não tem pré-requisito; A exige B concluído (AND); A conclui com e_a.
	var none: Array[StringName] = []
	var needs_b: Array[StringName] = [&"b"]
	var ev_a: Array[StringName] = [&"e_a"]
	var ev_b: Array[StringName] = [&"e_b"]
	var defs: Array[ObjectiveDefinition] = [_def(&"a", needs_b, ev_a), _def(&"b", none, ev_b)]
	return defs


func test_obj01_pre_requisito_pendente_nao_conclui() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	assert_eq(graph.status(&"a"), Enums.ObjectiveStatus.LOCKED, "A começa bloqueado")
	assert_eq(graph.status(&"b"), Enums.ObjectiveStatus.ACTIVE, "B sem pré-requisito começa ativo")
	var changed: Array[StringName] = graph.notify(&"e_a")
	assert_eq(changed.size(), 0, "evento de A não muda nada com B pendente")
	assert_eq(graph.status(&"a"), Enums.ObjectiveStatus.LOCKED, "A continua bloqueado (não conclui)")
	assert_eq(_names(graph.active_objectives()), PackedStringArray(["b"]), "só B aparece como ativo")


func test_obj01_pre_requisito_concluido_desbloqueia_e_depois_conclui() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	var changed: Array[StringName] = graph.notify(&"e_b")
	assert_eq(_names(changed), PackedStringArray(["b", "a"]), "B conclui e A desbloqueia no mesmo evento")
	assert_eq(graph.status(&"b"), Enums.ObjectiveStatus.COMPLETED, "B concluído")
	assert_eq(graph.status(&"a"), Enums.ObjectiveStatus.ACTIVE, "A ativo após o pré-requisito")
	assert_eq(_names(graph.active_objectives()), PackedStringArray(["a"]), "A é o único ativo")
	changed = graph.notify(&"e_a")
	assert_eq(_names(changed), PackedStringArray(["a"]), "A conclui com o evento dele")
	assert_eq(graph.status(&"a"), Enums.ObjectiveStatus.COMPLETED, "A concluído")


func test_evento_antes_do_pre_requisito_nao_conclui_nem_fica_guardado() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	graph.notify(&"e_a")
	graph.notify(&"e_b")
	assert_eq(graph.status(&"a"), Enums.ObjectiveStatus.ACTIVE, "e_a antes não conclui A depois do desbloqueio")
	assert_eq(graph.active_objectives().size(), 1, "A continua ativo, à espera do próprio evento")


func test_obj02_rotas_alternativas_or() -> void:
	var none: Array[StringName] = []
	var events: Array[StringName] = [&"route_short", &"route_long"]
	var defs: Array[ObjectiveDefinition] = [_def(&"exit", none, events)]
	var by_short: ObjectiveGraph = ObjectiveGraph.new(defs)
	assert_eq(_names(by_short.notify(&"route_short")), PackedStringArray(["exit"]), "rota curta conclui")
	var by_long: ObjectiveGraph = ObjectiveGraph.new(defs)
	assert_eq(_names(by_long.notify(&"route_long")), PackedStringArray(["exit"]), "rota longa conclui")
	assert_eq(by_long.status(&"exit"), Enums.ObjectiveStatus.COMPLETED, "qualquer das rotas basta")


func test_obj03_recompensa_entregue_uma_vez() -> void:
	var none: Array[StringName] = []
	var events: Array[StringName] = [&"ev"]
	var rewards: Array[StringName] = [&"item_one", &"item_two"]
	var graph: ObjectiveGraph = ObjectiveGraph.new([_def(&"r", none, events, rewards)])
	assert_eq(graph.take_rewards(&"r").size(), 0, "sem conclusão não há recompensa")
	graph.notify(&"ev")
	assert_eq(_names(graph.take_rewards(&"r")), PackedStringArray(["item_one", "item_two"]), "recompensas na conclusão")
	assert_eq(graph.take_rewards(&"r").size(), 0, "segunda chamada não entrega de novo")
	graph.notify(&"ev")
	assert_eq(graph.take_rewards(&"r").size(), 0, "evento repetido não reabre a recompensa")


func test_evento_repetido_nao_conclui_duas_vezes() -> void:
	var none: Array[StringName] = []
	var events: Array[StringName] = [&"ev"]
	var graph: ObjectiveGraph = ObjectiveGraph.new([_def(&"x", none, events)])
	assert_eq(_names(graph.notify(&"ev")), PackedStringArray(["x"]), "primeiro evento conclui")
	assert_eq(graph.notify(&"ev").size(), 0, "segundo evento não muda nada")
	assert_eq(graph.notify(&"ev").size(), 0, "terceiro evento não muda nada")
	assert_eq(graph.status(&"x"), Enums.ObjectiveStatus.COMPLETED, "continua concluído")


func test_evento_vazio_ou_desconhecido_nao_faz_nada() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	assert_eq(graph.notify(&"").size(), 0, "evento vazio")
	assert_eq(graph.notify(&"nao_existe").size(), 0, "evento que nenhum objetivo usa")
	assert_eq(graph.status(&"a"), Enums.ObjectiveStatus.LOCKED, "estado inalterado")


func test_objetivo_bloqueado_nao_aparece_como_ativo() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	assert_false(graph.active_objectives().has(&"a"), "A bloqueado fora da lista de ativos")
	assert_eq(graph.status(&"desconhecido"), Enums.ObjectiveStatus.LOCKED, "id desconhecido devolve LOCKED")
	assert_false(graph.has_objective(&"desconhecido"), "has_objective distingue o id desconhecido")


func test_to_dict_from_dict_idempotente() -> void:
	var first: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	first.notify(&"e_b")
	first.take_rewards(&"b")
	var saved: Dictionary = first.to_dict()
	var second: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	second.from_dict(saved)
	assert_eq(second.to_dict(), saved, "from_dict(to_dict()) reproduz o estado")
	second.from_dict(saved)
	assert_eq(second.to_dict(), saved, "carregar duas vezes não muda nada")
	assert_eq(second.last_load_problems().size(), 0, "carga limpa não tem problemas")


func test_to_dict_usa_nomes_do_enum() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	var statuses: Dictionary = graph.to_dict()["status"]
	assert_eq(statuses["a"], "LOCKED", "A bloqueado vira o nome")
	assert_eq(statuses["b"], "ACTIVE", "B ativo vira o nome")


func test_restaurado_continua_igual_ao_continuo() -> void:
	var continuous: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	continuous.notify(&"e_b")
	var resumed: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	resumed.from_dict(continuous.to_dict())
	var expected: Array[StringName] = continuous.notify(&"e_a")
	var actual: Array[StringName] = resumed.notify(&"e_a")
	assert_eq(_names(actual), _names(expected), "mesmas mudanças depois de carregar")
	assert_eq(resumed.to_dict(), continuous.to_dict(), "mesmo estado depois de continuar")


func test_from_dict_ignora_id_desconhecido_e_status_invalido() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	graph.from_dict({"status": {"fantasma": "ACTIVE", "b": "TALVEZ"}, "rewarded": ["fantasma"]})
	assert_eq(graph.last_load_problems().size(), 3, "três problemas anotados")
	assert_eq(graph.status(&"b"), Enums.ObjectiveStatus.ACTIVE, "B fica no estado inicial com status inválido")
	assert_false(graph.has_objective(&"fantasma"), "id desconhecido não entra no grafo")


func test_from_dict_recalcula_bloqueio_pelos_pre_requisitos() -> void:
	# Dado inconsistente: A marcado ACTIVE sem B concluído. A carga deve voltar a LOCKED.
	var graph: ObjectiveGraph = ObjectiveGraph.new(_chain_defs())
	graph.from_dict({"status": {"a": "ACTIVE", "b": "ACTIVE"}, "rewarded": []})
	assert_eq(graph.status(&"a"), Enums.ObjectiveStatus.LOCKED, "A volta a bloqueado")
	assert_eq(_names(graph.active_objectives()), PackedStringArray(["b"]), "só B ativo")


func test_from_dict_nao_entrega_recompensa_ja_entregue() -> void:
	var none: Array[StringName] = []
	var events: Array[StringName] = [&"ev"]
	var rewards: Array[StringName] = [&"item"]
	var graph: ObjectiveGraph = ObjectiveGraph.new([_def(&"r", none, events, rewards)])
	graph.notify(&"ev")
	graph.take_rewards(&"r")
	var saved: Dictionary = graph.to_dict()
	var reloaded: ObjectiveGraph = ObjectiveGraph.new([_def(&"r", none, events, rewards)])
	reloaded.from_dict(saved)
	assert_eq(reloaded.take_rewards(&"r").size(), 0, "recompensa já entregue continua entregue após carregar")


func test_validate_detecta_problemas() -> void:
	var none: Array[StringName] = []
	var events: Array[StringName] = [&"ev"]
	var needs_ghost: Array[StringName] = [&"fantasma"]
	var cyc_x: Array[StringName] = [&"cy"]
	var cyc_y: Array[StringName] = [&"cx"]
	var defs: Array[ObjectiveDefinition] = [
		_def(&"dup", none, events),
		_def(&"dup", none, events),
		_def(&"sem_evento", none, [] as Array[StringName]),
		_def(&"sem_pre", needs_ghost, events),
		_def(&"cx", cyc_x, events),
		_def(&"cy", cyc_y, events),
	]
	var problems: PackedStringArray = ObjectiveGraph.validate(defs)
	var joined: String = "; ".join(problems)
	assert_true(joined.contains("id repetido: dup"), "id repetido: " + joined)
	assert_true(joined.contains("sem_evento"), "objetivo sem evento: " + joined)
	assert_true(joined.contains("pre-requisito desconhecido fantasma"), "pré-requisito desconhecido: " + joined)
	assert_true(joined.contains("ciclo"), "ciclo: " + joined)


func test_validate_aceita_definicao_valida() -> void:
	assert_eq(ObjectiveGraph.validate(_chain_defs()).size(), 0, "grafo de exemplo não tem problemas")


func test_ciclo_deixa_objetivos_bloqueados() -> void:
	var cyc_x: Array[StringName] = [&"cy"]
	var cyc_y: Array[StringName] = [&"cx"]
	var events: Array[StringName] = [&"ev"]
	var graph: ObjectiveGraph = ObjectiveGraph.new([_def(&"cx", cyc_x, events), _def(&"cy", cyc_y, events)])
	assert_eq(graph.active_objectives().size(), 0, "ciclo nunca ativa")
	assert_eq(graph.notify(&"ev").size(), 0, "ciclo nunca conclui")
