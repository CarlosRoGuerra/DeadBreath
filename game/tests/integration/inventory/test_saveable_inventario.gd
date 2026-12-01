extends TestCase
## F5-003 (COMPONENT_CONTRACTS §12, papel Saveable): o InventoryComponent está no grupo "saveable", tem persist_id,
## save_state() devolve o estado e load_state(data) restaura sem sinais por item. Idempotente: salvar, carregar e salvar
## de novo dá o mesmo dicionário. Autor: Gameplay Engineer.

const CATALOG: ItemCatalog = preload("res://content/data/items/item_catalog.tres")

var _doses_signals: int = 0
var _loaded_signals: int = 0


func _inventory(starting_units: int) -> InventoryComponent:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var inventory: InventoryComponent = InventoryComponent.new()
	inventory.catalog = CATALOG
	inventory.capacity_slots = 6
	inventory.starting_inhaler_units = starting_units
	inventory.persist_id = &"inventory_test"
	root.add_child(inventory)
	return inventory


func test_papel_saveable_registrado() -> void:
	var inventory: InventoryComponent = _inventory(1)
	assert_true(inventory.is_in_group(&"saveable"), "grupo saveable")
	assert_true(inventory.is_in_group(&"inventory"), "grupo inventory (usado pelo pickup)")
	assert_eq(inventory.persist_id, &"inventory_test", "persist_id")
	assert_true(inventory.has_method("save_state") and inventory.has_method("load_state"), "métodos do papel")


func test_save_state_traz_as_cargas_da_bombinha() -> void:
	var inventory: InventoryComponent = _inventory(1)
	var state: Dictionary = inventory.save_state()
	var rows: Array = state["items"]
	assert_eq(rows.size(), 1, "uma linha: a bombinha inicial")
	var row: Dictionary = rows[0]
	assert_eq(row["item_id"], "inhaler", "item")
	assert_eq(row["charges"], 3, "3 cargas")


func test_load_state_e_idempotente() -> void:
	var source: InventoryComponent = _inventory(2)
	source.consume_dose(&"inhaler")
	source.add_units(&"house_key", 1)
	var saved: Dictionary = source.save_state()
	var target: InventoryComponent = _inventory(0)
	target.load_state(saved)
	assert_eq(target.save_state(), saved, "primeira carga: mesmo estado")
	target.load_state(target.save_state())
	assert_eq(target.save_state(), saved, "carregar de novo não muda nada")
	assert_eq(target.get_doses(&"inhaler"), 5, "cargas restauradas")
	assert_eq(target.get_count(&"house_key"), 1, "chave restaurada")


func test_load_state_substitui_o_inicial() -> void:
	# Um inventário novo começa com 1 bombinha; o estado salvo não tem bombinha: ela some.
	var target: InventoryComponent = _inventory(1)
	target.load_state({"items": []})
	assert_eq(target.get_doses(&"inhaler"), 0, "a bombinha inicial não sobrevive ao carregamento")


func test_load_state_nao_emite_doses_changed_mas_avisa_o_fim() -> void:
	var inventory: InventoryComponent = _inventory(1)
	_doses_signals = 0
	_loaded_signals = 0
	inventory.doses_changed.connect(_on_doses)
	inventory.state_loaded.connect(_on_loaded)
	inventory.load_state({"items": [{"item_id": "inhaler", "quantity": 1, "charges": 1}]})
	assert_eq(_doses_signals, 0, "carga de estado não é acontecimento por item")
	assert_eq(_loaded_signals, 1, "state_loaded avisa quem depende das cargas")
	assert_eq(inventory.get_doses(&"inhaler"), 1, "restaurado")


func test_uso_salvo_e_recarregado_preserva_a_contagem() -> void:
	var inventory: InventoryComponent = _inventory(1)
	inventory.use(&"inhaler")
	var saved: Dictionary = inventory.save_state()
	var fresh: InventoryComponent = _inventory(0)
	fresh.load_state(saved)
	assert_eq(fresh.get_doses(&"inhaler"), 2, "uma dose usada antes do salvamento")
	assert_eq(fresh.save_state(), saved, "estado idêntico")


func _on_doses(_item_id: StringName, _doses: int) -> void:
	_doses_signals += 1


func _on_loaded() -> void:
	_loaded_signals += 1
