class_name ItemCatalog
extends Resource
## ItemCatalog (L1, DATA_STRUCTURES §4, F5-003): lista de ItemDefinition do jogo (content/data/items/item_catalog.tres).
## Os ids são únicos; get_definition devolve null para id desconhecido.

@export var items: Array[ItemDefinition] = []


func get_definition(item_id: StringName) -> ItemDefinition:
	for definition: ItemDefinition in items:
		if definition != null and definition.id == item_id:
			return definition
	return null


## Ids que aparecem mais de uma vez (defeito de conteúdo). Vazio = catálogo válido.
func duplicate_ids() -> PackedStringArray:
	var seen: Dictionary = {}
	var out: PackedStringArray = PackedStringArray()
	for definition: ItemDefinition in items:
		if definition == null:
			continue
		var key: String = str(definition.id)
		if seen.has(key) and not out.has(key):
			out.append(key)
		seen[key] = true
	return out
