class_name SnapshotOpenResult
extends RefCounted
## Resultado de SnapshotSchema.open_envelope (L1, DATA_STRUCTURES §6, D5-02).
## reason = SnapshotSchema.OK ou o motivo da recusa (SYSTEM_ARCHITECTURE §14). Com recusa, state fica vazio.
## Autor: Director, no papel de Software Architect (F5-005a).

var reason: StringName = &""
var state: Dictionary = {}
var schema_version: int = 0
var chapter_id: StringName = &""
var checkpoint_id: StringName = &""
var timestamp_utc: String = ""


func is_ok() -> bool:
	return reason == SnapshotSchema.OK


static func refused(why: StringName) -> SnapshotOpenResult:
	var result: SnapshotOpenResult = SnapshotOpenResult.new()
	result.reason = why
	return result
