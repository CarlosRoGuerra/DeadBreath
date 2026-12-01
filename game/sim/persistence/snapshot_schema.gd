class_name SnapshotSchema
extends RefCounted
## SnapshotSchema (L1, DATA_STRUCTURES §6, decisão D5-02; F5-005a): envelope do snapshot de checkpoint.
## build_envelope monta o envelope JSON legível a partir do estado de simulação (Dictionary só com tipos nativos);
## open_envelope confere e devolve o estado.
##
## Decisões (D5-02, ARCH-001):
## - O estado vai em "payload" como base64 de var_to_bytes. O JSON do Godot muda 96% dos doubles no ida e volta; o
##   var_to_bytes grava floats e inteiros de 64 bits sem perda (o estado do RNG é um int comum).
## - A abertura confere, nesta ordem: campos do envelope, versão do esquema (maior: recusa; menor: migração, que
##   ainda não existe), major.minor da engine, codificação, base64 e SHA-256 dos bytes. Só então decodifica, com
##   bytes_to_var (nunca a variante com objetos: o arquivo não instancia código). Estado que não é Dictionary ou que
##   contém objeto é recusado.
## - Só tipos nativos no estado (sem Object, Callable, Signal ou RID): build_envelope recusa o resto com push_error e
##   devolve {}.
## - O base64 é validado por expressão regular antes de decodificar, para um arquivo adulterado não gerar erro do
##   motor.
## Puro: sem árvore de cena, sem autoload e sem arquivo. Quem grava e lê o envelope é o SaveService (L0); quem coleta e
## aplica o estado é o CheckpointManager (L2, F5-005b).
## Autor: Director, no papel de Software Architect (F5-005a).

const SCHEMA_VERSION: int = 1
const PAYLOAD_ENCODING: String = "godot_var_b64"

## Motivos de SnapshotOpenResult.reason.
const OK: StringName = &"ok"
const EMPTY: StringName = &"empty"
const BAD_ENVELOPE: StringName = &"bad_envelope"
const NEWER_VERSION: StringName = &"newer_version"
const NO_MIGRATION: StringName = &"no_migration"
const ENGINE_MISMATCH: StringName = &"engine_mismatch"
const BAD_ENCODING: StringName = &"bad_encoding"
const BAD_BASE64: StringName = &"bad_base64"
const HASH_MISMATCH: StringName = &"hash_mismatch"
const NOT_DICTIONARY: StringName = &"not_dictionary"
const UNSAFE_CONTENT: StringName = &"unsafe_content"

const KEY_SCHEMA: String = "schema_version"
const KEY_CHAPTER: String = "chapter_id"
const KEY_CHECKPOINT: String = "checkpoint_id"
const KEY_TIMESTAMP: String = "timestamp_utc"
const KEY_ENGINE: String = "engine_version"
const KEY_ENCODING: String = "payload_encoding"
const KEY_HASH: String = "payload_sha256"
const KEY_PAYLOAD: String = "payload"
const BASE64_PATTERN: String = "^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$"
const HASH_PATTERN: String = "^[0-9a-f]{64}$"

## Tipos aceitos no estado (Variant.Type): nativos, sem Object, Callable, Signal nem RID.
const PLAIN_TYPES: Array[int] = [
	TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH,
	TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_VECTOR4, TYPE_VECTOR4I, TYPE_RECT2, TYPE_RECT2I,
	TYPE_QUATERNION, TYPE_BASIS, TYPE_TRANSFORM2D, TYPE_TRANSFORM3D, TYPE_AABB, TYPE_PLANE, TYPE_PROJECTION, TYPE_COLOR,
	TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY,
	TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY,
	TYPE_PACKED_VECTOR4_ARRAY, TYPE_PACKED_COLOR_ARRAY, TYPE_ARRAY, TYPE_DICTIONARY,
]


## Envelope do snapshot (DATA §6). state só com tipos nativos; senão push_error e {}.
static func build_envelope(chapter_id: StringName, checkpoint_id: StringName, timestamp_utc: String,
		engine_version: String, state: Dictionary) -> Dictionary:
	if not is_plain(state):
		push_error("SnapshotSchema: estado com tipo não nativo (Object, Callable, Signal ou RID); snapshot não montado")
		return {}
	var bytes: PackedByteArray = var_to_bytes(state)
	return {
		KEY_SCHEMA: SCHEMA_VERSION,
		KEY_CHAPTER: String(chapter_id),
		KEY_CHECKPOINT: String(checkpoint_id),
		KEY_TIMESTAMP: timestamp_utc,
		KEY_ENGINE: engine_version,
		KEY_ENCODING: PAYLOAD_ENCODING,
		KEY_HASH: payload_sha256(bytes),
		KEY_PAYLOAD: Marshalls.raw_to_base64(bytes),
	}


## Abre o envelope (já lido do JSON) e devolve o estado, ou a recusa com o motivo. build_engine_version é a versão da
## build que está lendo (engine_version_string).
static func open_envelope(envelope: Dictionary, build_engine_version: String) -> SnapshotOpenResult:
	if envelope.is_empty():
		return SnapshotOpenResult.refused(EMPTY)
	for key: String in [KEY_SCHEMA, KEY_ENGINE, KEY_ENCODING, KEY_HASH, KEY_PAYLOAD]:
		if not envelope.has(key):
			return SnapshotOpenResult.refused(BAD_ENVELOPE)
	var version_value: Variant = envelope[KEY_SCHEMA]
	if typeof(version_value) != TYPE_INT and typeof(version_value) != TYPE_FLOAT:
		return SnapshotOpenResult.refused(BAD_ENVELOPE)
	var version: int = roundi(float(version_value))
	if version > SCHEMA_VERSION:
		return SnapshotOpenResult.refused(NEWER_VERSION)
	if version < SCHEMA_VERSION and not can_migrate(version):
		return SnapshotOpenResult.refused(NO_MIGRATION)
	if major_minor(str(envelope[KEY_ENGINE])) != major_minor(build_engine_version):
		return SnapshotOpenResult.refused(ENGINE_MISMATCH)
	if str(envelope[KEY_ENCODING]) != PAYLOAD_ENCODING:
		return SnapshotOpenResult.refused(BAD_ENCODING)
	var payload: String = str(envelope[KEY_PAYLOAD])
	var expected_hash: String = str(envelope[KEY_HASH]).to_lower()
	if not _matches(BASE64_PATTERN, payload) or payload.is_empty():
		return SnapshotOpenResult.refused(BAD_BASE64)
	if not _matches(HASH_PATTERN, expected_hash):
		return SnapshotOpenResult.refused(BAD_ENVELOPE)
	var bytes: PackedByteArray = Marshalls.base64_to_raw(payload)
	if bytes.is_empty():
		return SnapshotOpenResult.refused(BAD_BASE64)
	if payload_sha256(bytes) != expected_hash:
		return SnapshotOpenResult.refused(HASH_MISMATCH)
	var decoded: Variant = bytes_to_var(bytes)
	if typeof(decoded) != TYPE_DICTIONARY:
		return SnapshotOpenResult.refused(NOT_DICTIONARY)
	var state: Dictionary = decoded as Dictionary
	if not is_plain(state):
		return SnapshotOpenResult.refused(UNSAFE_CONTENT)
	var result: SnapshotOpenResult = SnapshotOpenResult.new()
	result.reason = OK
	result.state = state
	result.schema_version = version
	result.chapter_id = StringName(str(envelope.get(KEY_CHAPTER, "")))
	result.checkpoint_id = StringName(str(envelope.get(KEY_CHECKPOINT, "")))
	result.timestamp_utc = str(envelope.get(KEY_TIMESTAMP, ""))
	return result


## SHA-256 dos bytes, em hexadecimal minúsculo (64 caracteres).
static func payload_sha256(bytes: PackedByteArray) -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish().hex_encode()


## Versão da engine no formato do envelope, a partir de Engine.get_version_info() (o L2 passa o dicionário).
static func engine_version_string(info: Dictionary) -> String:
	return "%d.%d.%d.%s" % [int(_field(info, "major", 0)), int(_field(info, "minor", 0)), int(_field(info, "patch", 0)),
		str(_field(info, "status", ""))]


static func _field(data: Dictionary, key: String, fallback: Variant) -> Variant:
	return data[key] if data.has(key) else fallback


## "4.7.2.stable" → "4.7". Versões com o mesmo major.minor leem os snapshots umas das outras (RSK-08).
static func major_minor(version: String) -> String:
	var parts: PackedStringArray = version.split(".")
	if parts.size() < 2:
		return version
	return "%s.%s" % [parts[0], parts[1]]


## Há migração de `from_version` para SCHEMA_VERSION? Na versão 1 não há nenhuma versão anterior.
static func can_migrate(_from_version: int) -> bool:
	return false


## Só tipos nativos, em profundidade (chaves e valores de dicionários, itens de arrays).
static func is_plain(value: Variant) -> bool:
	var kind: int = typeof(value)
	if not PLAIN_TYPES.has(kind):
		return false
	if kind == TYPE_ARRAY:
		for item: Variant in value as Array:
			if not is_plain(item):
				return false
	elif kind == TYPE_DICTIONARY:
		var dictionary: Dictionary = value as Dictionary
		for key: Variant in dictionary.keys():
			if not is_plain(key) or not is_plain(dictionary[key]):
				return false
	return true


static func _matches(pattern: String, text: String) -> bool:
	var regex: RegEx = RegEx.new()
	regex.compile(pattern)
	return regex.search(text) != null
