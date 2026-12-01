class_name InventoryComponent
extends Node
## InventoryComponent (L2, COMPONENT_CONTRACTS §10 e §12; F2-005 -> F5-003): adaptador do InventoryModel (L1) no jogador.
## Saveable (§12): grupo "saveable", @export persist_id, save_state() e load_state(data). Entra no grupo "inventory",
## para o pickup perguntar quanto cabe (accept_count) antes de emitir EventBus.item_picked.
## Alimentado pelo EventBus.item_picked (pickups). Não conhece a fisiologia nem outros componentes (PLR-INV-1): o PlayerRoot
## escuta doses_changed e repassa as cargas da bombinha ao PhysiologyComponent.
## O jogador começa com starting_inhaler_units bombinhas (1 unidade = 3 cargas).
## O modelo é criado no primeiro uso (_ready ou primeira chamada), então funciona fora da árvore nos testes.

## Cargas de um item mudaram (uso ou soma). doses = cargas totais do item.
signal doses_changed(item_id: StringName, doses: int)
## Qualquer mudança no conteúdo (para a interface).
signal inventory_changed()
## Estado carregado com load_state. Sem doses_changed por item (carga de estado não é acontecimento); quem depende das
## cargas (PlayerRoot, que repassa a bombinha à fisiologia) se ressincroniza aqui.
signal state_loaded()

const GROUP: StringName = &"inventory"
const SAVEABLE_GROUP: StringName = &"saveable"
const INHALER_ITEM: StringName = &"inhaler"
const LOG_CATEGORY: StringName = &"inventory"

@export var persist_id: StringName = &"inventory_player"
## Catálogo de itens (content/data/items/item_catalog.tres), vindo da cena do jogador.
@export var catalog: ItemCatalog = null
## Slots do inventário (InventoryModel).
@export var capacity_slots: int = 6
@export var starting_inhaler_units: int = 1

var _model: InventoryModel = null


func _ready() -> void:
	if persist_id.is_empty():
		Log.error(LOG_CATEGORY, "InventoryComponent sem persist_id; o inventário fica fora do checkpoint")
	add_to_group(GROUP)
	add_to_group(SAVEABLE_GROUP)
	_ensure_model()
	EventBus.item_picked.connect(_on_item_picked)


func _exit_tree() -> void:
	if EventBus.item_picked.is_connected(_on_item_picked):
		EventBus.item_picked.disconnect(_on_item_picked)


## Cargas totais do item (a bombinha: doses). É o número que o PlayerRoot passa à fisiologia.
func get_doses(item_id: StringName) -> int:
	_ensure_model()
	return _model.charges(item_id)


## Unidades do item (a bombinha parcialmente usada conta como 1).
func get_count(item_id: StringName) -> int:
	_ensure_model()
	return _model.count(item_id)


## O item existe no catálogo? Pickup de id desconhecido fica no mundo (erro de conteúdo).
func knows_item(item_id: StringName) -> bool:
	_ensure_model()
	return _model.definition(item_id) != null


## Quantas unidades cabem agora. O pickup usa isto antes de emitir item_picked: o que não cabe fica no mundo.
func accept_count(item_id: StringName, quantity: int) -> int:
	_ensure_model()
	return _model.accept_count(item_id, quantity)


## Soma unidades (pickup ou teste). Devolve as unidades aceitas.
func add_units(item_id: StringName, units: int) -> int:
	_ensure_model()
	if _model.definition(item_id) == null:
		Log.error(LOG_CATEGORY, "item '%s' fora do catálogo; nada guardado" % item_id)
		return 0
	var accepted: int = _model.add(item_id, units)
	if accepted > 0:
		doses_changed.emit(item_id, _model.charges(item_id))
	return accepted


## Motivo da recusa de uso (ItemUseResult): not_usable, empty ou ok. Não consome nada.
func check_use(item_id: StringName) -> StringName:
	_ensure_model()
	return _model.check_use(item_id)


## Consome uma carga. Não aplica efeito: quem chama (PlayerRoot.use_item) aplica o efeito antes.
func use(item_id: StringName) -> ItemUseResult:
	_ensure_model()
	var result: ItemUseResult = _model.use(item_id)
	if result.success:
		doses_changed.emit(item_id, _model.charges(item_id))
	return result


## Consome uma carga sem efeito (atalho da F2, usado pelos testes para esvaziar a bombinha).
func consume_dose(item_id: StringName) -> bool:
	return use(item_id).success


## Papel Saveable (§12): estado do inventário para o snapshot (DATA §6).
func save_state() -> Dictionary:
	_ensure_model()
	return _model.to_dict()


## Papel Saveable (§12): restaura o estado sem emitir doses_changed. Idempotente: load_state(save_state()) não muda nada.
func load_state(data: Dictionary) -> void:
	_ensure_model()
	_model.from_dict(data)
	state_loaded.emit()


func _ensure_model() -> void:
	if _model != null:
		return
	if catalog == null:
		Log.error(LOG_CATEGORY, "InventoryComponent sem catalog; nenhum item é reconhecido")
	_model = InventoryModel.new(capacity_slots, catalog)
	_model.changed.connect(_on_model_changed)
	if starting_inhaler_units > 0:
		_model.add(INHALER_ITEM, starting_inhaler_units)


func _on_model_changed() -> void:
	inventory_changed.emit()


func _on_item_picked(item_id: StringName, quantity: int, _persist_id: StringName) -> void:
	add_units(item_id, quantity)
