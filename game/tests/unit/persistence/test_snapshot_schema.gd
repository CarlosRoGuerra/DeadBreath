extends TestCase
## SnapshotSchema (F5-005a, decisão D5-02; DATA_STRUCTURES §6, SYSTEM_ARCHITECTURE §14).
## Exatidão do ida e volta pelo JSON (ARCH-001), recusas de abertura e conteúdo só com tipos nativos.
## Autor: Director, no papel de Software Architect.

const ENGINE_VERSION: String = "4.7.2.stable"
const RNG_STATE: int = 9223372036854775807
const RNG_STATE_NEGATIVE: int = -9223372036854775807


## Estado com valores que o JSON do Godot corromperia: doubles de 53 bits e inteiros de 64 bits.
func _state() -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var doubles: Array[float] = []
	for _index: int in range(200):
		doubles.append(rng.randf() * 100.0)
	return {
		"rng_states": {"physiology": RNG_STATE, "acoustics": RNG_STATE_NEGATIVE, "ai_observer": rng.state},
		"player": {
			"position": Vector3(1.25, 0.0, -3.5), "rotation_y": 0.1 + 0.2, "stance": 1,
			"physiology": {"respiratory": {"severity": 1.0 / 3.0, "exertion_ema": 2.0 / 7.0, "state": &"NORMAL"}},
		},
		"doubles": doubles,
		"consumed_pickups": [&"pickup_inhaler_bathroom", &"pickup_water_kitchen"],
		"world": {&"door_kitchen_back": {"state": 2}},
	}


## O envelope passa pelo JSON como passaria pelo SaveService (texto e volta).
func _through_json(envelope: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(envelope))
	return parsed as Dictionary


func _envelope() -> Dictionary:
	return SnapshotSchema.build_envelope(&"ch1_intrusion", &"ch1_cp_kitchen", "2026-11-30T12:00:00Z", ENGINE_VERSION, _state())


func test_ida_e_volta_pelo_json_e_exato() -> void:
	var original: Dictionary = _state()
	var result: SnapshotOpenResult = SnapshotSchema.open_envelope(_through_json(_envelope()), ENGINE_VERSION)
	assert_eq(result.reason, SnapshotSchema.OK, "abre o snapshot")
	assert_true(result.state == original, "o estado volta idêntico (deep equal)")
	var rngs: Dictionary = result.state["rng_states"] as Dictionary
	assert_eq(typeof(rngs["physiology"]), TYPE_INT, "o estado do RNG volta como int, não como float nem string")
	assert_eq(int(rngs["physiology"]), RNG_STATE, "inteiro de 64 bits exato (máximo)")
	assert_eq(int(rngs["acoustics"]), RNG_STATE_NEGATIVE, "inteiro de 64 bits exato (negativo)")
	var back: Array = result.state["doubles"] as Array
	var source: Array = original["doubles"] as Array
	var exact: int = 0
	for index: int in range(source.size()):
		exact += int(float(back[index]) == float(source[index]))
	assert_eq(exact, source.size(), "os 200 doubles voltam bit a bit (%d de %d)" % [exact, source.size()])
	assert_eq(result.chapter_id, &"ch1_intrusion", "capítulo do envelope")
	assert_eq(result.checkpoint_id, &"ch1_cp_kitchen", "checkpoint do envelope")


func test_controle_o_json_puro_corromperia_os_doubles() -> void:
	# A razão da D5-02 (ARCH-001): pelo JSON, a maioria dos doubles muda.
	var source: Array = _state()["doubles"] as Array
	var parsed: Array = JSON.parse_string(JSON.stringify(source)) as Array
	var changed: int = 0
	for index: int in range(source.size()):
		changed += int(float(parsed[index]) != float(source[index]))
	note("doubles alterados pelo JSON puro: %d de %d" % [changed, source.size()])
	assert_true(changed > source.size() / 2, "o JSON puro altera a maioria dos doubles (%d de %d)" % [changed, source.size()])


func test_envelope_legivel_tem_os_campos_de_data_6() -> void:
	var envelope: Dictionary = _envelope()
	for key: String in ["schema_version", "chapter_id", "checkpoint_id", "timestamp_utc", "engine_version",
			"payload_encoding", "payload_sha256", "payload"]:
		assert_true(envelope.has(key), "campo %s" % key)
	assert_eq(int(envelope["schema_version"]), SnapshotSchema.SCHEMA_VERSION, "versão do esquema")
	assert_eq(str(envelope["payload_encoding"]), "godot_var_b64", "codificação")
	assert_eq(str(envelope["payload_sha256"]).length(), 64, "SHA-256 em hexadecimal")


func test_payload_adulterado_e_recusado_pelo_hash() -> void:
	var envelope: Dictionary = _through_json(_envelope())
	var payload: String = str(envelope["payload"])
	# Troca um caractere do meio por outro válido em base64: o base64 continua válido, o hash não confere.
	var middle: int = payload.length() / 2
	var swapped: String = "A" if payload[middle] != "A" else "B"
	envelope["payload"] = payload.substr(0, middle) + swapped + payload.substr(middle + 1)
	assert_eq(SnapshotSchema.open_envelope(envelope, ENGINE_VERSION).reason, SnapshotSchema.HASH_MISMATCH, "hash diferente: recusa")


func test_base64_invalido_e_recusado_sem_erro_do_motor() -> void:
	var envelope: Dictionary = _through_json(_envelope())
	envelope["payload"] = "isto não é base64!"
	assert_eq(SnapshotSchema.open_envelope(envelope, ENGINE_VERSION).reason, SnapshotSchema.BAD_BASE64, "base64 inválido: recusa")


func test_versoes_e_codificacao() -> void:
	var newer: Dictionary = _through_json(_envelope())
	newer["schema_version"] = SnapshotSchema.SCHEMA_VERSION + 1
	assert_eq(SnapshotSchema.open_envelope(newer, ENGINE_VERSION).reason, SnapshotSchema.NEWER_VERSION, "versão maior: recusa")
	var older: Dictionary = _through_json(_envelope())
	older["schema_version"] = 0
	assert_eq(SnapshotSchema.open_envelope(older, ENGINE_VERSION).reason, SnapshotSchema.NO_MIGRATION, "versão menor sem migração: recusa")
	assert_eq(SnapshotSchema.open_envelope(_through_json(_envelope()), "4.8.0.stable").reason, SnapshotSchema.ENGINE_MISMATCH,
		"engine 4.8: recusa")
	assert_eq(SnapshotSchema.open_envelope(_through_json(_envelope()), "4.7.3.stable").reason, SnapshotSchema.OK,
		"engine 4.7.3 (mesmo major.minor): abre")
	var encoding: Dictionary = _through_json(_envelope())
	encoding["payload_encoding"] = "json"
	assert_eq(SnapshotSchema.open_envelope(encoding, ENGINE_VERSION).reason, SnapshotSchema.BAD_ENCODING, "codificação desconhecida: recusa")


func test_envelope_vazio_ou_incompleto() -> void:
	assert_eq(SnapshotSchema.open_envelope({}, ENGINE_VERSION).reason, SnapshotSchema.EMPTY, "vazio (o SaveService devolve {} para JSON corrompido)")
	var partial: Dictionary = _through_json(_envelope())
	partial.erase("payload_sha256")
	assert_eq(SnapshotSchema.open_envelope(partial, ENGINE_VERSION).reason, SnapshotSchema.BAD_ENVELOPE, "sem o hash: recusa")


func test_estado_que_nao_e_dicionario_e_recusado() -> void:
	var bytes: PackedByteArray = var_to_bytes([1, 2, 3])
	var envelope: Dictionary = _through_json(_envelope())
	envelope["payload"] = Marshalls.raw_to_base64(bytes)
	envelope["payload_sha256"] = SnapshotSchema.payload_sha256(bytes)
	assert_eq(SnapshotSchema.open_envelope(envelope, ENGINE_VERSION).reason, SnapshotSchema.NOT_DICTIONARY, "payload com Array: recusa")


func test_estado_com_objeto_nao_e_montado() -> void:
	expect_engine_error("SnapshotSchema: estado com tipo não nativo")
	var state: Dictionary = {"bad": RefCounted.new()}
	assert_true(SnapshotSchema.build_envelope(&"c", &"p", "", ENGINE_VERSION, state).is_empty(), "objeto no estado: nada é montado")
	assert_false(SnapshotSchema.is_plain({"ok": [1, Vector3.ONE, {&"k": "v"}], "bad": [Callable()]}), "Callable aninhado não é nativo")


func test_versao_da_engine_formatada_a_partir_do_dicionario() -> void:
	var text: String = SnapshotSchema.engine_version_string({"major": 4, "minor": 7, "patch": 2, "status": "stable"})
	assert_eq(text, "4.7.2.stable", "formato do envelope")
	assert_eq(SnapshotSchema.major_minor(text), "4.7", "major.minor")
