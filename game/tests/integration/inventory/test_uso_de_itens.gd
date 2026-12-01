extends TestCase
## F5-003: uso de itens pelo jogador (PlayerRoot.use_item). A bombinha segue a F2 (cooldown na fisiologia, sem consumir na
## recusa, tecla Q). Itens sem efeito ligado recusam sem consumir. Restauração do checkpoint devolve as cargas à fisiologia.
## Água (GAME-005): o efeito é o de consumível da fisiologia (RespiratoryModel.apply_consumable), mas o PhysiologyComponent
## ainda não expõe essa API; até lá a água é recusada (ver relatório F5-003). Autor: Gameplay Engineer.

const WorldScript := preload("res://tests/integration/player/fixtures/player_world.gd")
const SETTLE_FRAMES: int = 6

var _previous: Dictionary = {}
var _failures: Array[StringName] = []


func before_all() -> void:
	Settings.autosave = false


func after_all() -> void:
	Settings.autosave = true


func before_each() -> void:
	_previous = WorldScript.override_settings({&"motion_reduction": 0.0, &"mouse_sensitivity": 0.12, &"invert_y": false, &"fov": 75.0})
	_failures.clear()


func after_each() -> void:
	WorldScript.restore_settings(_previous)


func _on_failed(reason: StringName) -> void:
	_failures.append(reason)


func _player(root: Node3D) -> PlayerRoot:
	WorldScript.add_box(root, Vector3(0.0, -0.5, -5.0), Vector3(6.0, 1.0, 16.0), &"wood")
	return WorldScript.spawn_player(root, Vector3.ZERO)


func test_usar_bombinha_pelo_use_item_consome_e_informa_a_fisiologia() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var player: PlayerRoot = _player(root)
	await wait_physics_frames(SETTLE_FRAMES)
	var result: ItemUseResult = player.use_item(&"inhaler")
	assert_true(result.success, "bombinha usada")
	assert_eq(result.reason, ItemUseResult.OK, "motivo ok")
	assert_eq(result.consumed, 1, "uma carga consumida")
	assert_eq(player.get_inventory().get_doses(&"inhaler"), 2, "2 doses restantes")
	assert_eq(player.get_physiology().get_snapshot().medication_charges, 2, "fisiologia recebe 2")


func test_recusa_por_cooldown_nao_consome_nem_muda_a_fisiologia() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var player: PlayerRoot = _player(root)
	await wait_physics_frames(SETTLE_FRAMES)
	player.item_use_failed.connect(_on_failed)
	assert_true(player.use_item(&"inhaler").success, "primeiro uso")
	var refused: ItemUseResult = player.use_item(&"inhaler")
	assert_false(refused.success, "segundo uso em cooldown é recusado")
	assert_eq(refused.reason, ItemUseResult.COOLDOWN, "motivo cooldown")
	assert_eq(refused.consumed, 0, "nada consumido")
	assert_eq(player.get_inventory().get_doses(&"inhaler"), 2, "a recusa não consome")
	assert_eq(_failures, [&"cooldown"] as Array[StringName], "sinal com o motivo cooldown")


func test_sem_cargas_recusa_com_no_doses() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var player: PlayerRoot = _player(root)
	await wait_physics_frames(SETTLE_FRAMES)
	player.item_use_failed.connect(_on_failed)
	player.get_inventory().consume_dose(&"inhaler")
	player.get_inventory().consume_dose(&"inhaler")
	player.get_inventory().consume_dose(&"inhaler")
	var result: ItemUseResult = player.use_item(&"inhaler")
	assert_eq(result.reason, ItemUseResult.EMPTY, "motivo empty")
	assert_eq(_failures, [&"no_doses"] as Array[StringName], "sinal no_doses, como na F2")


func test_chave_recusa_como_nao_usavel_sem_consumir() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var player: PlayerRoot = _player(root)
	await wait_physics_frames(SETTLE_FRAMES)
	player.item_use_failed.connect(_on_failed)
	player.get_inventory().add_units(&"house_key", 1)
	var result: ItemUseResult = player.use_item(&"house_key")
	assert_eq(result.reason, ItemUseResult.NOT_USABLE, "chave não tem uso")
	assert_eq(player.get_inventory().get_count(&"house_key"), 1, "a chave continua no inventário")
	assert_eq(_failures, [&"not_usable"] as Array[StringName], "sinal not_usable")


func test_agua_aplica_o_efeito_e_consome_uma_unidade() -> void:
	# Director (GAME-005): PhysiologyComponent.apply_consumable ligado; a água reduz a tosse (DATA §1.7).
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var player: PlayerRoot = _player(root)
	await wait_physics_frames(SETTLE_FRAMES)
	player.get_inventory().add_units(&"water", 2)
	var result: ItemUseResult = player.use_item(&"water")
	assert_true(result.success, "a água é usada")
	assert_eq(player.get_inventory().get_count(&"water"), 1, "consome uma unidade")
	var respiratory: Dictionary = player.get_physiology().to_dict()["respiratory"] as Dictionary
	var effects: Dictionary = respiratory["consumable_effects"] as Dictionary
	assert_true(float(effects["water"]) > 0.0, "o efeito da água está ativo na fisiologia (%.2f s)" % float(effects["water"]))


func test_carregar_o_estado_devolve_as_cargas_a_fisiologia() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var player: PlayerRoot = _player(root)
	await wait_physics_frames(SETTLE_FRAMES)
	player.get_inventory().load_state({"items": [{"item_id": "inhaler", "quantity": 1, "charges": 1}]})
	await wait_physics_frames(1)
	assert_eq(player.get_physiology().get_snapshot().medication_charges, 1, "a fisiologia ressincronizada ao carregar")
	assert_true(player.use_item(&"inhaler").success, "a bombinha restante pode ser usada")
	assert_eq(player.get_physiology().get_snapshot().medication_charges, 0, "e a fisiologia recebe zero")
