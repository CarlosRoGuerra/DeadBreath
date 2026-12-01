class_name ItemUseResult
extends RefCounted
## ItemUseResult (L1, DATA_STRUCTURES §4, F5-003): resultado de usar um item.
## reason: &"ok", &"cooldown" (o efeito recusou: a fisiologia tem o cooldown da bombinha, DATA §1.7),
## &"empty" (sem cargas) ou &"not_usable" (item sem uso ou sem efeito ligado). Só &"ok" tem success = true.

const OK: StringName = &"ok"
const COOLDOWN: StringName = &"cooldown"
const EMPTY: StringName = &"empty"
const NOT_USABLE: StringName = &"not_usable"

var success: bool = false
var consumed: int = 0
var reason: StringName = NOT_USABLE


func _init(result_reason: StringName = NOT_USABLE, consumed_count: int = 0) -> void:
	reason = result_reason
	success = result_reason == OK
	consumed = consumed_count if success else 0
