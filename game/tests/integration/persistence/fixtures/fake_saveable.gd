extends Node
## Saveable de teste (papel de COMPONENT_CONTRACTS §12): guarda um valor e conta as chamadas de load_state.

@export var persist_id: StringName = &""
var value: float = 0.0
var loads: int = 0


func _ready() -> void:
	add_to_group(&"saveable")


func save_state() -> Dictionary:
	return {"value": value}


func load_state(data: Dictionary) -> void:
	loads += 1
	value = float(data.get("value", 0.0))
