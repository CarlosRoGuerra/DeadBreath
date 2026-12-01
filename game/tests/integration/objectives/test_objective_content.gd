extends TestCase
## F5-004: definições do slice (content/data/objectives/ch1/*.tres) e dica de objetivo (ObjectiveHint, L3).
## Cobre: os .tres carregam e validam; a sequência do capítulo 1 pelos eventos previstos (OR nas duas rotas e nas
## duas chaves); a tabela pt-BR tem um texto por objetivo; a dica mostra o objetivo principal ativo, troca
## quando o grafo muda e some sem objetivo ativo. Autor: Gameplay Engineer.

const DEFINITIONS_DIR: String = "res://content/data/objectives/ch1/"
const TABLE_PATH: String = "res://content/data/objectives/objectives_pt_br.json"
const LISTEN_ID: StringName = &"ch1_listen_message"
const KEY_ID: StringName = &"ch1_find_key"
const EXIT_ID: StringName = &"ch1_exit_house"
const EVENT_HEARD: StringName = &"ch1_clue_c1_03_heard"
const EVENT_KEY_KITCHEN: StringName = &"ch1_key_found_kitchen"
const EVENT_KEY_SERVICE: StringName = &"ch1_key_found_service"
const EVENT_EXIT_SHORT: StringName = &"ch1_exit_reached_short_route"
const EVENT_EXIT_LONG: StringName = &"ch1_exit_reached_long_route"


func _slice_definitions() -> Array[ObjectiveDefinition]:
	var out: Array[ObjectiveDefinition] = []
	for file_name: String in ["ch1_listen_message.tres", "ch1_find_key.tres", "ch1_exit_house.tres"]:
		var definition: ObjectiveDefinition = load(DEFINITIONS_DIR + file_name) as ObjectiveDefinition
		assert_not_null(definition, "definição carrega: " + file_name)
		out.append(definition)
	return out


func _build_hint(manager: ObjectiveManager) -> ObjectiveHint:
	var hint: ObjectiveHint = ObjectiveHint.new()
	hint.name = "Dica"
	hint.manager_path = NodePath("../Manager")
	manager.get_parent().add_child(hint)
	return hint


func test_definicoes_do_slice_carregam_e_validam() -> void:
	var defs: Array[ObjectiveDefinition] = _slice_definitions()
	assert_eq(defs.size(), 3, "três objetivos no capítulo 1")
	assert_eq(ObjectiveGraph.validate(defs).size(), 0, "grafo do slice sem problemas")


func test_estado_inicial_do_slice() -> void:
	# Director (D5-06): a mensagem é opcional e não bloqueia a chave (o início trancado no quarto travava a cadeia).
	var graph: ObjectiveGraph = ObjectiveGraph.new(_slice_definitions())
	assert_eq(graph.status(LISTEN_ID), Enums.ObjectiveStatus.ACTIVE, "ouvir a mensagem começa ativo (secundário)")
	assert_eq(graph.status(KEY_ID), Enums.ObjectiveStatus.ACTIVE, "achar a chave começa ativo (D5-06)")
	assert_eq(graph.status(EXIT_ID), Enums.ObjectiveStatus.LOCKED, "sair espera a chave")


func test_sequencia_do_capitulo_com_as_duas_chaves_e_as_duas_rotas() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_slice_definitions())
	assert_eq(graph.status(KEY_ID), Enums.ObjectiveStatus.ACTIVE, "chave ativa sem a mensagem (D5-06)")
	graph.notify(EVENT_KEY_SERVICE)
	assert_eq(graph.status(KEY_ID), Enums.ObjectiveStatus.COMPLETED, "a chave da área de serviço também conta")
	assert_eq(graph.status(EXIT_ID), Enums.ObjectiveStatus.ACTIVE, "sair ativo depois da chave")
	graph.notify(EVENT_EXIT_LONG)
	assert_eq(graph.status(EXIT_ID), Enums.ObjectiveStatus.COMPLETED, "a rota longa também conclui a fuga")
	assert_eq(graph.active_objectives(), [LISTEN_ID] as Array[StringName], "só a mensagem opcional continua ativa")
	graph.notify(EVENT_HEARD)
	assert_eq(graph.active_objectives().size(), 0, "ouvida a mensagem, nada mais ativo no capítulo")


func test_rota_curta_sem_a_chave_nao_conclui_a_fuga() -> void:
	var graph: ObjectiveGraph = ObjectiveGraph.new(_slice_definitions())
	graph.notify(EVENT_HEARD)
	graph.notify(EVENT_EXIT_SHORT)
	assert_eq(graph.status(EXIT_ID), Enums.ObjectiveStatus.LOCKED, "sem a chave, a rota curta não conclui a fuga")
	graph.notify(EVENT_KEY_KITCHEN)
	graph.notify(EVENT_EXIT_SHORT)
	assert_eq(graph.status(EXIT_ID), Enums.ObjectiveStatus.COMPLETED, "com a chave, a rota curta conclui")


func test_tabela_tem_texto_para_cada_objetivo() -> void:
	var texts: Dictionary = ObjectiveHint.load_table(TABLE_PATH)
	for id: StringName in [LISTEN_ID, KEY_ID, EXIT_ID]:
		var key: String = "objective." + String(id)
		assert_true(texts.has(key), "texto para " + key)
		assert_false(str(texts.get(key, "")).is_empty(), "texto não vazio para " + key)


func test_dica_mostra_o_ativo_e_troca_quando_o_grafo_muda() -> void:
	var manager: ObjectiveManager = ObjectiveManager.new()
	manager.name = "Manager"
	manager.persist_id = &"objectives"
	manager.definitions = _slice_definitions()
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	root.add_child(manager)
	var hint: ObjectiveHint = _build_hint(manager)
	assert_true(hint.is_hint_visible(), "dica visível com objetivo ativo")
	# Director (D5-06): a chave começa ativa e a dica prefere o principal; a mensagem opcional aparece por último.
	assert_eq(hint.get_label_text(), "Achar a chave da porta da frente", "primeiro objetivo ativo (principal)")
	manager.notify_event(EVENT_KEY_KITCHEN)
	assert_eq(hint.get_label_text(), "Sair da casa", "dica passa à fuga")
	manager.notify_event(EVENT_EXIT_LONG)
	assert_eq(hint.get_label_text(), "Ouvir a mensagem da secretária eletrônica", "sobra a mensagem opcional")
	manager.notify_event(EVENT_HEARD)
	assert_false(hint.is_hint_visible(), "sem objetivo ativo, a dica some")


func test_dica_prefere_objetivo_principal() -> void:
	var none: Array[StringName] = []
	var secondary: ObjectiveDefinition = ObjectiveDefinition.new()
	secondary.id = LISTEN_ID
	secondary.kind = &"secondary"
	secondary.prerequisites = none
	secondary.completion_events = [&"x_listen"] as Array[StringName]
	var main: ObjectiveDefinition = ObjectiveDefinition.new()
	main.id = EXIT_ID
	main.kind = &"main"
	main.prerequisites = none
	main.completion_events = [EVENT_EXIT_LONG] as Array[StringName]
	var defs: Array[ObjectiveDefinition] = [secondary, main]
	var manager: ObjectiveManager = ObjectiveManager.new()
	manager.name = "Manager"
	manager.persist_id = &"objectives"
	manager.definitions = defs
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	root.add_child(manager)
	var hint: ObjectiveHint = _build_hint(manager)
	assert_eq(hint.get_label_text(), "Sair da casa", "objetivo principal ganha da lista de ativos")


func test_dica_atualiza_depois_de_carregar_estado() -> void:
	var manager: ObjectiveManager = ObjectiveManager.new()
	manager.name = "Manager"
	manager.persist_id = &"objectives"
	manager.definitions = _slice_definitions()
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	root.add_child(manager)
	var hint: ObjectiveHint = _build_hint(manager)
	var other: ObjectiveGraph = ObjectiveGraph.new(_slice_definitions())
	other.notify(EVENT_HEARD)
	other.notify(EVENT_KEY_SERVICE)
	manager.load_state(other.to_dict())
	assert_eq(hint.get_label_text(), "Sair da casa", "carga de estado refresca a dica")
