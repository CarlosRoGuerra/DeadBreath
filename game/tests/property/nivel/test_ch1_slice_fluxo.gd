extends TestCase
## F5-007a: fluxo do capítulo 1 na cena jogável (ch1_slice.tscn) por eventos simulados. Cobre: a ligação das chaves e da
## pista aos objetivos; a porta da frente trancada até ch1_find_key; o fim nas duas rotas e sem chave; o checkpoint e a
## restauração na cena real (a chave volta e a porta volta a trancar); a pista do cômodo lida por área. Não percorre a
## casa com entrada simulada (isso é F5-007c). Autor: Level Designer (F5-007a).

const Fx := preload("res://tests/property/nivel/fixtures/ch1_slice_fixture.gd")

var _saved_dir: String = ""


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()


func after_each() -> void:
	SaveService.base_dir = _saved_dir
	if get_tree().paused:
		get_tree().paused = false


func _open() -> Dictionary:
	var slice: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	return slice


func test_porta_da_frente_comeca_trancada_e_abre_com_a_chave_da_cozinha() -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	var front: Door = Fx.door(root, Fx.FRONT_DOOR)
	assert_not_null(front, "a porta da frente existe")
	if front == null:
		return
	assert_eq(front.get_state(), Door.State.LOCKED, "a porta da frente nasce trancada")
	assert_eq(manager.status(&"ch1_find_key"), Enums.ObjectiveStatus.ACTIVE, "achar a chave começa ativo")
	assert_true(Fx.take(root, Fx.KITCHEN_KEY, slice["player"] as Node), "a chave da cozinha é apanhada")
	await wait_physics_frames(2)
	assert_eq(manager.status(&"ch1_find_key"), Enums.ObjectiveStatus.COMPLETED, "a chave da cozinha conclui ch1_find_key")
	assert_eq(front.get_state(), Door.State.CLOSED, "ch1_find_key destranca a porta da frente (fechada, pronta para abrir)")
	await release_and_flush(root)


func test_chave_da_lavanderia_tambem_conclui_achar_a_chave() -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	assert_true(Fx.take(root, Fx.SERVICE_KEY, slice["player"] as Node), "a chave da lavanderia é apanhada")
	await wait_physics_frames(2)
	assert_eq(manager.status(&"ch1_find_key"), Enums.ObjectiveStatus.COMPLETED, "a fonte de serviço também conclui (OR)")
	await release_and_flush(root)


func test_ouvir_a_secretaria_e_secundario_e_nao_bloqueia() -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	var clue: ClueSpot = _clue(root, Fx.CLUE_LISTEN)
	assert_not_null(clue, "a pista CLUE-C1-03 existe")
	if clue == null:
		return
	assert_eq(manager.kind_of(&"ch1_listen_message"), &"secondary", "ch1_listen_message é secundário")
	assert_true(clue.read(), "a secretária é lida")
	await wait_physics_frames(2)
	assert_eq(manager.status(&"ch1_listen_message"), Enums.ObjectiveStatus.COMPLETED, "ouvir a mensagem conclui o secundário")
	assert_eq(manager.status(&"ch1_find_key"), Enums.ObjectiveStatus.ACTIVE, "ouvir a mensagem não conclui a chave (não bloqueia nada)")
	await release_and_flush(root)


func test_saida_pela_rota_curta_conclui_e_mostra_o_fim_curto() -> void:
	await _run_exit(Fx.ZONE_SHORT, &"ch1_exit_house_short", "rota curta")


func test_saida_pela_rota_longa_conclui_e_mostra_o_fim_longo() -> void:
	await _run_exit(Fx.ZONE_LONG, &"ch1_exit_house_long", "rota longa")


func test_saida_sem_a_chave_nao_conclui_nem_mostra_o_fim() -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	var screen: SliceEndScreen = slice["screen"] as SliceEndScreen
	var wiring: LevelObjectiveWiring = slice["wiring"] as LevelObjectiveWiring
	var player: Node = slice["player"] as Node
	Fx.enter(Fx.zone(wiring, Fx.ZONE_SHORT), player)
	Fx.enter(Fx.zone(wiring, Fx.ZONE_EXIT), player)
	await wait_physics_frames(2)
	assert_ne(manager.status(&"ch1_exit_house"), Enums.ObjectiveStatus.COMPLETED, "sem ch1_find_key a saída não conclui")
	assert_false(screen.is_showing(), "sem o fim do objetivo, a tela de fim não aparece")
	await release_and_flush(root)


func test_checkpoint_restaura_a_chave_e_volta_a_trancar_a_porta_na_cena_real() -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	var checkpoint: CheckpointManager = slice["checkpoint"] as CheckpointManager
	var front: Door = Fx.door(root, Fx.FRONT_DOOR)
	var player: Node = slice["player"] as Node
	checkpoint.reach(Fx.CHECKPOINT_START)
	assert_true(checkpoint.has_checkpoint(), "o checkpoint do início é gravado")
	assert_true(Fx.take(root, Fx.KITCHEN_KEY, player), "a chave da cozinha é apanhada depois do checkpoint")
	await wait_physics_frames(2)
	assert_eq(manager.status(&"ch1_find_key"), Enums.ObjectiveStatus.COMPLETED, "com a chave, ch1_find_key conclui")
	assert_true(checkpoint.restore_last(), "o snapshot é aceito")
	await wait_physics_frames(2)
	assert_eq(manager.status(&"ch1_find_key"), Enums.ObjectiveStatus.ACTIVE, "a restauração volta ch1_find_key a ativo")
	assert_eq(front.get_state(), Door.State.LOCKED, "a restauração volta a trancar a porta da frente")
	assert_not_null(Fx.pickup(root, Fx.KITCHEN_KEY), "a chave que foi apanhada volta ao mundo (respawn)")
	assert_true(Fx.take(root, Fx.KITCHEN_KEY, player), "a chave respawnada pode ser apanhada de novo")
	await wait_physics_frames(2)
	assert_eq(manager.status(&"ch1_find_key"), Enums.ObjectiveStatus.COMPLETED, "apanhada de novo, a chave conclui outra vez")
	assert_eq(front.get_state(), Door.State.CLOSED, "e a porta da frente destranca de novo")
	await release_and_flush(root)


func test_pista_do_corredor_e_lida_por_area_com_legenda() -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var clue: ClueSpot = _clue(root, Fx.CLUE_OVERHEARD)
	assert_not_null(clue, "a pista CLUE-C1-04 existe")
	if clue == null:
		return
	var requested: Array[StringName] = []
	var on_subtitle: Callable = func(text_key: StringName, _duration: float) -> void:
		requested.append(text_key)
	EventBus.subtitle_requested.connect(on_subtitle)
	Fx.enter(clue.get_node("Zone") as Area3D, slice["player"] as Node)
	Fx.enter(clue.get_node("Zone") as Area3D, slice["player"] as Node)
	EventBus.subtitle_requested.disconnect(on_subtitle)
	assert_true(clue.has_been_read(), "entrar na área lê a pista")
	assert_eq(requested, [&"clue.c1_04"] as Array[StringName], "a legenda da pista é pedida uma vez (pelo ClueVoicePlayer)")
	await release_and_flush(root)


func _run_exit(zone_name: String, label: StringName, route_text: String) -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	var screen: SliceEndScreen = slice["screen"] as SliceEndScreen
	var wiring: LevelObjectiveWiring = slice["wiring"] as LevelObjectiveWiring
	var player: Node = slice["player"] as Node
	assert_true(Fx.take(root, Fx.KITCHEN_KEY, player), "a chave é apanhada (%s)" % label)
	await wait_physics_frames(2)
	Fx.enter(Fx.zone(wiring, zone_name), player)
	assert_eq(wiring.last_route(), &"short" if zone_name == Fx.ZONE_SHORT else &"long", "a passagem guarda a rota (%s)" % route_text)
	Fx.enter(Fx.zone(wiring, Fx.ZONE_EXIT), player)
	await wait_physics_frames(2)
	assert_eq(manager.status(&"ch1_exit_house"), Enums.ObjectiveStatus.COMPLETED, "sair pela %s conclui a saída" % route_text)
	assert_true(screen.is_showing(), "o fim aparece ao concluir a saída (%s)" % route_text)
	var expected: String = SliceEndScreen.full_text_for(&"short" if zone_name == Fx.ZONE_SHORT else &"long")
	assert_eq(screen.shown_text(), expected, "o texto do fim é o da %s" % route_text)
	await release_and_flush(root)


func _clue(root: Node, clue_id: StringName) -> ClueSpot:
	for node: Node in root.get_tree().get_nodes_in_group(ClueSpot.GROUP):
		var clue: ClueSpot = node as ClueSpot
		if clue != null and clue.clue_id == clue_id and root.is_ancestor_of(clue):
			return clue
	return null

func test_foto_da_geladeira_mostra_a_legenda_sem_som() -> void:
	var slice: Dictionary = await _open()
	var root: Node = slice["root"] as Node
	var clue: ClueSpot = _clue(root, &"CLUE-C1-02")
	assert_not_null(clue, "a foto CLUE-C1-02 existe")
	if clue == null:
		return
	var text: ClueTextDisplay = clue.get_node_or_null("ClueTextDisplay") as ClueTextDisplay
	assert_not_null(text, "a foto tem o texto da pista (sem voz)")
	var requested: Array[StringName] = []
	var on_subtitle: Callable = func(text_key: StringName, _duration: float) -> void:
		requested.append(text_key)
	EventBus.subtitle_requested.connect(on_subtitle)
	clue.read()
	EventBus.subtitle_requested.disconnect(on_subtitle)
	assert_eq(requested, [&"clue.c1_02"] as Array[StringName], "a foto pede a legenda clue.c1_02, uma vez")
	await release_and_flush(root)
