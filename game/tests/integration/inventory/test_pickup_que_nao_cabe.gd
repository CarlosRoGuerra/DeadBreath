extends TestCase
## F5-003 (COMPONENT_CONTRACTS §3 e §10): pickup que não cabe no inventário fica no mundo, com a quantidade restante.
## Emite EventBus.item_picked só com o que coube. Sem inventário na cena, a quantidade inteira (como na F1).
## Autor: Gameplay Engineer.

const CATALOG: ItemCatalog = preload("res://content/data/items/item_catalog.tres")
const PICKUP_SCENE: PackedScene = preload("res://components/world/pickup.tscn")

var _picked_item: Array[StringName] = []
var _picked_quantity: Array[int] = []


func before_each() -> void:
	_picked_item.clear()
	_picked_quantity.clear()
	EventBus.item_picked.connect(_on_item_picked)


func after_each() -> void:
	if EventBus.item_picked.is_connected(_on_item_picked):
		EventBus.item_picked.disconnect(_on_item_picked)


func _on_item_picked(item_id: StringName, quantity: int, _persist_id: StringName) -> void:
	_picked_item.append(item_id)
	_picked_quantity.append(quantity)


## Mundo com um inventário (capacidade em slots) e um pickup por item, todos na árvore de teste.
func _world(capacity_slots: int, starting_units: int) -> Dictionary:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var inventory: InventoryComponent = InventoryComponent.new()
	inventory.catalog = CATALOG
	inventory.capacity_slots = capacity_slots
	inventory.starting_inhaler_units = starting_units
	inventory.persist_id = &"inventory_test"
	root.add_child(inventory)
	return {"root": root, "inventory": inventory}


func _pickup(root: Node3D, item_id: StringName, quantity: int, persist: StringName) -> Pickup:
	var pickup: Pickup = PICKUP_SCENE.instantiate() as Pickup
	pickup.item_id = item_id
	pickup.quantity = quantity
	pickup.persist_id = persist
	root.add_child(pickup)
	return pickup


func _context(root: Node3D) -> InteractionContext:
	var context: InteractionContext = InteractionContext.new()
	context.actor = root
	return context


func test_inventario_cheio_deixa_o_pickup_no_mundo() -> void:
	var world: Dictionary = _world(1, 0)
	var inventory: InventoryComponent = world["inventory"]
	inventory.add_units(&"house_key", 1)
	var root: Node3D = world["root"]
	var pickup: Pickup = _pickup(root, &"distraction_can", 2, &"pk_lata_1")
	pickup.interact(_context(root))
	assert_eq(_picked_item.size(), 0, "nada coube: sem item_picked")
	assert_false(pickup.is_queued_for_deletion(), "o pickup continua no mundo")
	assert_eq(pickup.quantity, 2, "quantidade restante intacta")


func test_pegar_parte_deixa_o_restante_no_mundo() -> void:
	var world: Dictionary = _world(1, 0)
	var inventory: InventoryComponent = world["inventory"]
	var root: Node3D = world["root"]
	# Bombinha: uma pilha cabe 2 unidades. Três no mundo: pega 2, deixa 1.
	var pickup: Pickup = _pickup(root, &"inhaler", 3, &"pk_bombinha_3")
	pickup.interact(_context(root))
	assert_eq(_picked_item.size(), 1, "um item_picked")
	assert_eq(_picked_quantity[0], 2, "emitido só o que coube")
	assert_eq(inventory.get_count(&"inhaler"), 2, "o inventário ficou com 2 unidades")
	assert_false(pickup.is_queued_for_deletion(), "o restante fica no mundo")
	assert_eq(pickup.quantity, 1, "quantidade restante")


func test_pegar_tudo_remove_o_pickup() -> void:
	var world: Dictionary = _world(6, 0)
	var root: Node3D = world["root"]
	var pickup: Pickup = _pickup(root, &"inhaler", 1, &"pk_bombinha_1")
	pickup.interact(_context(root))
	assert_eq(_picked_quantity, [1] as Array[int], "a unidade inteira")
	assert_true(pickup.is_queued_for_deletion(), "o pickup some")


func test_sem_inventario_na_cena_emite_a_quantidade_inteira() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var pickup: Pickup = _pickup(root, &"house_key", 4, &"pk_sem_inv")
	pickup.interact(_context(root))
	assert_eq(_picked_quantity, [4] as Array[int], "comportamento da F1 mantido")
	assert_true(pickup.is_queued_for_deletion(), "o pickup some")


func test_item_fora_do_catalogo_fica_no_mundo() -> void:
	var world: Dictionary = _world(6, 0)
	var root: Node3D = world["root"]
	var pickup: Pickup = _pickup(root, &"nada", 1, &"pk_nada")
	pickup.interact(_context(root))
	assert_eq(_picked_item.size(), 0, "id desconhecido não é emitido")
	assert_false(pickup.is_queued_for_deletion(), "fica no mundo (erro de conteúdo)")
