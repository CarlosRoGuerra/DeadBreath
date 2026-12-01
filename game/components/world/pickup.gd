class_name Pickup
extends Interactable
## Pickup (L2, COMPONENT_CONTRACTS §3, F1-007; F5-003). Ao ser apanhado emite EventBus.item_picked com a quantidade que
## coube no inventário (InventoryComponent.accept_count) e se remove. O que não coube fica no mundo, com a quantidade
## restante. Sem inventário na cena (testes de interação), a quantidade inteira é emitida, como antes.
## persist_id é obrigatório (ARC-02): sem ele o pickup fica inerte e registra Log.error.
## F5-005b: não é Saveable. Pegar o pickup o remove do mundo (queue_free, como antes). O CheckpointManager guarda a
## lista dos consumidos (consumed_pickups) e a quantidade restante dos parciais, e respawna o que foi pego depois do
## checkpoint (DATA_STRUCTURES §6). O grupo "pickup" é o que ele varre.

const LOG_CATEGORY: StringName = &"interaction"
const GROUP: StringName = &"pickup"

@export var persist_id: StringName = &""
@export var item_id: StringName = &""
@export var quantity: int = 1

var _inert: bool = false
var _consumed: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	if persist_id.is_empty():
		_inert = true
		Log.error(LOG_CATEGORY, "pickup '%s' sem persist_id; fica inerte e não é salvo" % name)


func can_interact(_context: InteractionContext) -> bool:
	return not _inert and not _consumed and quantity > 0


func interact(context: InteractionContext) -> void:
	if not can_interact(context):
		return
	var taken: int = _take_count()
	if taken <= 0:
		return
	EventBus.item_picked.emit(item_id, taken, persist_id)
	quantity -= taken
	interacted.emit(context.actor)
	if quantity <= 0:
		_consumed = true
		queue_free()


## Quantas unidades o inventário da cena aceita agora. Sem inventário na cena, tudo.
func _take_count() -> int:
	if not is_inside_tree():
		return quantity
	var inventory: InventoryComponent = get_tree().get_first_node_in_group(InventoryComponent.GROUP) as InventoryComponent
	if inventory == null:
		return quantity
	if not inventory.knows_item(item_id):
		Log.error(LOG_CATEGORY, "pickup '%s': item '%s' fora do catálogo; fica no mundo" % [name, item_id])
		return 0
	return inventory.accept_count(item_id, quantity)
