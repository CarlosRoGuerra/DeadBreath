extends TestCase
## F5-003 (UI mínima, L3): InventoryPanel lista os itens com unidades e cargas, seleciona, usa pelo caminho do jogador e
## mostra o motivo de recusa. Abre e fecha por código e pela ação "inventory" (Tab; Director, F5-007). Autor: Gameplay Engineer.

const WorldScript := preload("res://tests/integration/player/fixtures/player_world.gd")
const SETTLE_FRAMES: int = 6

var _previous: Dictionary = {}


func before_all() -> void:
	Settings.autosave = false


func after_all() -> void:
	Settings.autosave = true


func before_each() -> void:
	_previous = WorldScript.override_settings({&"motion_reduction": 0.0, &"mouse_sensitivity": 0.12, &"invert_y": false, &"fov": 75.0})


func after_each() -> void:
	WorldScript.restore_settings(_previous)


## Mundo com o jogador e o painel (o painel acha o jogador pelo grupo "player").
func _world() -> Dictionary:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	WorldScript.add_box(root, Vector3(0.0, -0.5, -5.0), Vector3(6.0, 1.0, 16.0), &"wood")
	var player: PlayerRoot = WorldScript.spawn_player(root, Vector3.ZERO)
	var panel: InventoryPanel = add_child_autofree(InventoryPanel.new()) as InventoryPanel
	return {"player": player, "panel": panel}


func test_comeca_fechado_e_abre_com_a_bombinha_listada() -> void:
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	assert_false(panel.is_open(), "fechado no início")
	panel.open()
	assert_true(panel.is_open(), "aberto")
	assert_eq(panel.get_item_texts(), PackedStringArray(["Bombinha x1 (3 doses)"]), "uma bombinha, 3 doses")


func test_selecionar_e_usar_pelo_caminho_do_jogador() -> void:
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	var player: PlayerRoot = world["player"]
	panel.open()
	panel.select_item(&"inhaler")
	var result: ItemUseResult = panel.use_selected()
	assert_true(result.success, "uso aceito")
	assert_eq(panel.get_status_text(), "Usado.", "feedback de sucesso")
	assert_eq(player.get_inventory().get_doses(&"inhaler"), 2, "uma dose consumida pelo jogador")
	assert_eq(panel.get_item_texts(), PackedStringArray(["Bombinha x1 (2 doses)"]), "lista atualizada")


func test_sem_selecao_nao_usa_nada() -> void:
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	var player: PlayerRoot = world["player"]
	panel.open()
	var result: ItemUseResult = panel.use_selected()
	assert_false(result.success, "nada selecionado")
	assert_eq(panel.get_status_text(), "Selecione um item.", "feedback de seleção")
	assert_eq(player.get_inventory().get_doses(&"inhaler"), 3, "nada consumido")


func test_motivo_de_recusa_aparece_na_tela() -> void:
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	var player: PlayerRoot = world["player"]
	player.get_inventory().add_units(&"house_key", 1)
	panel.open()
	panel.select_item(&"house_key")
	panel.use_selected()
	assert_eq(panel.get_status_text(), "Este item não pode ser usado agora.", "chave não tem uso")
	assert_eq(player.get_inventory().get_count(&"house_key"), 1, "a chave continua")


func test_lista_mostra_a_chave_quando_entra_no_inventario() -> void:
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	var player: PlayerRoot = world["player"]
	panel.open()
	player.get_inventory().add_units(&"house_key", 1)
	assert_true(panel.get_item_texts().has("Chave de casa x1"), "a lista atualiza com o sinal do inventário")


func test_sem_doses_a_lista_fica_vazia() -> void:
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	var player: PlayerRoot = world["player"]
	panel.open()
	player.get_inventory().consume_dose(&"inhaler")
	player.get_inventory().consume_dose(&"inhaler")
	player.get_inventory().consume_dose(&"inhaler")
	assert_eq(panel.get_item_texts(), PackedStringArray(), "sem itens, sem botões")


func test_fechar_esconde_e_para_de_ouvir() -> void:
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	panel.open()
	panel.close()
	assert_false(panel.is_open(), "fechado")
	var player: PlayerRoot = world["player"]
	player.get_inventory().add_units(&"house_key", 1)
	assert_false(panel.get_item_texts().has("Chave de casa x1"), "fechado não atualiza a lista")


func test_acao_inventory_tab_e_remapeavel_e_alterna_o_painel() -> void:
	# Director (D5-07, F5-007): ação "inventory" com Tab por padrão, no remapeamento, e o painel alterna com ela.
	var world: Dictionary = _world()
	await wait_physics_frames(SETTLE_FRAMES)
	var panel: InventoryPanel = world["panel"]
	assert_true(InputMap.has_action(&"inventory"), "a ação existe")
	assert_true(InputBindings.rebindable_actions().has("inventory"), "a ação é remapeável")
	var entries: Array = InputBindings.action_entries(&"inventory")
	assert_eq(entries.size(), 1, "uma ligação padrão")
	if entries.size() == 1:
		assert_eq(int((entries[0] as Dictionary)["physical_keycode"]), KEY_TAB, "Tab por padrão")
	var press: InputEventAction = InputEventAction.new()
	press.action = &"inventory"
	press.pressed = true
	panel._unhandled_input(press)
	assert_true(panel.is_open(), "a ação abre o painel")
	panel._unhandled_input(press)
	assert_false(panel.is_open(), "e fecha de novo")
