class_name InventoryModel
extends RefCounted
## InventoryModel (L1, COMPONENT_CONTRACTS §10, F5-003): inventário puro, sem Node nem autoload (ARC-03).
## Guarda as cargas totais de cada item. Unidades = ceil(cargas / cargas por unidade): a bombinha tem 3 cargas
## por unidade (DATA §4, MASTER §9.2), então 1 unidade parcialmente usada ainda conta como 1.
## Capacidade em slots: cada slot guarda até max_stack unidades de um mesmo item (sem empilhamento, 1 unidade).
## Invariantes: INV-INV-1 cargas nunca negativas; INV-INV-2 slots usados nunca passam da capacidade;
## INV-INV-3 from_dict(to_dict()) é idempotente.
## O cooldown de efeito NÃO é daqui: a bombinha tem o seu na fisiologia (DATA §1.7). O mediador do jogador
## verifica o efeito antes de chamar use(), então use() só consome quando o efeito foi aplicado.

signal changed()

var _capacity: int = 0
var _catalog: ItemCatalog = null
## Cargas totais por item (id -> int). Entrada zero não existe.
var _charges: Dictionary = {}


func _init(capacity: int, catalog: ItemCatalog) -> void:
	_capacity = maxi(0, capacity)
	_catalog = catalog


func get_capacity() -> int:
	return _capacity


## Definição do item no catálogo, ou null (id desconhecido ou sem catálogo).
func definition(item_id: StringName) -> ItemDefinition:
	if _catalog == null:
		return null
	return _catalog.get_definition(item_id)


## Unidades do item (pilhas somadas, a última pode estar parcialmente usada).
func count(item_id: StringName) -> int:
	var item: ItemDefinition = definition(item_id)
	if item == null:
		return 0
	return _ceil_div(charges(item_id), _charges_per_unit(item))


## Cargas (doses) totais do item. Para a bombinha, é o número que a fisiologia recebe.
func charges(item_id: StringName) -> int:
	return int(_charges.get(item_id, 0))


## Slots ocupados por todos os itens.
func slots_used() -> int:
	var total: int = 0
	for key: Variant in _charges.keys():
		var item_id: StringName = StringName(str(key))
		total += _slots_for(item_id, count(item_id))
	return total


## Quantas unidades do item cabem agora (sem mudar nada). Quantidade inválida ou item desconhecido: 0.
func accept_count(item_id: StringName, quantity: int) -> int:
	var item: ItemDefinition = definition(item_id)
	if item == null or quantity <= 0:
		return 0
	var stack: int = _max_stack(item)
	var units: int = count(item_id)
	# Espaço livre na última pilha do próprio item, mais os slots livres inteiros.
	var room_in_last_slot: int = _slots_for(item_id, units) * stack - units
	var free_slots: int = maxi(0, _capacity - slots_used())
	return mini(quantity, room_in_last_slot + free_slots * stack)


## Adiciona só o que cabe. Devolve as unidades aceitas (0 se nada coube).
func add(item_id: StringName, quantity: int) -> int:
	var accepted: int = accept_count(item_id, quantity)
	if accepted <= 0:
		return 0
	_set_charges(item_id, charges(item_id) + accepted * _charges_per_unit(definition(item_id)))
	changed.emit()
	return accepted


## Remove unidades. false, sem mudar nada, se não há essa quantidade (INV-01).
func remove(item_id: StringName, quantity: int) -> bool:
	var item: ItemDefinition = definition(item_id)
	if item == null or quantity <= 0 or count(item_id) < quantity:
		return false
	_set_charges(item_id, charges(item_id) - quantity * _charges_per_unit(item))
	changed.emit()
	return true


## Motivo da recusa de uso, sem consumir: not_usable (sem catálogo, sem uso ou id desconhecido), empty (sem cargas)
## ou ok.
func check_use(item_id: StringName) -> StringName:
	var item: ItemDefinition = definition(item_id)
	if item == null or not item.is_usable():
		return ItemUseResult.NOT_USABLE
	if charges(item_id) <= 0:
		return ItemUseResult.EMPTY
	return ItemUseResult.OK


## Consome uma carga. Sem efeito próprio: quem chama aplica o efeito antes (o mediador do jogador).
func use(item_id: StringName) -> ItemUseResult:
	var reason: StringName = check_use(item_id)
	if reason != ItemUseResult.OK:
		return ItemUseResult.new(reason, 0)
	_set_charges(item_id, charges(item_id) - 1)
	changed.emit()
	return ItemUseResult.new(ItemUseResult.OK, 1)


## Estado para o checkpoint. Formato de DATA §6: {"items": [{item_id, quantity, charges}]}, ordenado por id.
## quantity é só informação: a fonte da verdade são as cargas.
func to_dict() -> Dictionary:
	var ids: Array[String] = []
	for key: Variant in _charges.keys():
		ids.append(str(key))
	ids.sort()
	var rows: Array[Dictionary] = []
	for id_text: String in ids:
		var item_id: StringName = StringName(id_text)
		rows.append({"item_id": id_text, "quantity": count(item_id), "charges": charges(item_id)})
	return {"items": rows}


## Restaura o estado sem emitir sinais (carga de estado não é acontecimento). Substitui o conteúdo atual.
## Ignora id desconhecido ou sem cargas. Não revalida a capacidade: o SnapshotSchema valida antes (F5-005a).
func from_dict(data: Dictionary) -> void:
	_charges = {}
	if not data.has("items"):
		return
	var rows_value: Variant = data["items"]
	if not (rows_value is Array):
		return
	var rows: Array = rows_value
	for entry: Variant in rows:
		if not (entry is Dictionary):
			continue
		var row: Dictionary = entry
		if not (row.has("item_id") and row.has("charges")):
			continue
		var item_id: StringName = StringName(str(row["item_id"]))
		var value: int = int(row["charges"])
		if definition(item_id) == null or value <= 0:
			continue
		_charges[item_id] = value


func _set_charges(item_id: StringName, value: int) -> void:
	if value <= 0:
		_charges.erase(item_id)
	else:
		_charges[item_id] = value


func _charges_per_unit(item: ItemDefinition) -> int:
	return maxi(1, item.charges)


func _max_stack(item: ItemDefinition) -> int:
	return maxi(1, item.max_stack) if item.stackable else 1


func _slots_for(item_id: StringName, units: int) -> int:
	var item: ItemDefinition = definition(item_id)
	if item == null or units <= 0:
		return 0
	return _ceil_div(units, _max_stack(item))


func _ceil_div(value: int, divisor: int) -> int:
	return ceili(float(value) / float(divisor))
