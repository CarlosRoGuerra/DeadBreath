extends TestCase
## F5-007b (D5-10): vozes provisórias das pistas do capítulo 1 em content/audio/voice_clues/ (manifesto e WAV).
## Para cada item confere: manifesto × disco, sha256 declarado × bytes, importação como AudioStreamWAV com a duração,
## a formatação e o número de amostras declarados, duração abaixo de 45 s (regra de dosagem), pico abaixo de -1 dBFS,
## e o registro: a secretária (alto-falante pequeno, banda de telefone) tem registro mais estreito que as conversas
## ouvidas, e nível de emissão proposto mais baixo. A geração bit a bit é conferida por
## `python tools/audio/check_regen.py --set clues`, não aqui.
## Autor: Audio Engineer (F5-007b).

const CLUES_DIR: String = "res://content/audio/voice_clues/"
const MANIFEST_PATH: String = "res://content/audio/voice_clues/manifest.json"
const EXPECTED_SAMPLE_RATE: int = 44100
const DURATION_TOLERANCE_S: float = 0.0005
const MAX_DURATION_S: float = 45.0
const PEAK_LIMIT_DBFS: float = -1.0
const EXPECTED_IDS: Array[String] = [
	"voice_clue_c1_01_intruders",
	"voice_clue_c1_03_bianca",
	"voice_clue_c1_04_rocha",
]
const DEVICE_ID: String = "voice_clue_c1_03_bianca"
## Largura do registro da secretária em relação à da conversa mais larga. Medido: 0,79 (ver AUDIO_DESIGN §10).
const DEVICE_WIDTH_RATIO_LIMIT: float = 0.9


func _read_manifest() -> Dictionary:
	var file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}


func _items() -> Array:
	var files: Variant = _read_manifest().get("files", [])
	if files is Array:
		return files
	return []


func _item(sound_id: String) -> Dictionary:
	for raw: Variant in _items():
		if raw is Dictionary and str((raw as Dictionary).get("sound_id", "")) == sound_id:
			return raw as Dictionary
	return {}


func _wav_names_on_disk() -> Array[String]:
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open(CLUES_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".wav"):
			out.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _stream(file: String) -> AudioStreamWAV:
	var res: Resource = load(CLUES_DIR + file)
	return res as AudioStreamWAV


func _sha256_hex(path: String) -> String:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


func test_manifest_lists_the_three_clips_and_every_wav_on_disk() -> void:
	assert_false(_read_manifest().is_empty(), "manifest.json ausente ou inválido")
	var listed: Dictionary = {}
	for item: Variant in _items():
		listed[str((item as Dictionary)["file"])] = true
	var on_disk: Array[String] = _wav_names_on_disk()
	assert_eq(on_disk.size(), EXPECTED_IDS.size(), "três WAV na pasta")
	assert_eq(listed.size(), on_disk.size(), "quantidade de WAV no manifesto e no disco")
	for name: String in on_disk:
		assert_true(listed.has(name), "WAV sem entrada no manifesto: " + name)


func test_each_expected_sound_id_is_provisional_voice_with_clue_and_key() -> void:
	for sound: String in EXPECTED_IDS:
		var item: Dictionary = _item(sound)
		assert_false(item.is_empty(), "%s no manifesto" % sound)
		if item.is_empty():
			continue
		assert_eq(str(item["role"]), "voice", "%s: papel voice" % sound)
		assert_true(bool(item["provisional"]), "%s: marcada provisória" % sound)
		assert_eq(int(item["variation"]), 1, "%s: uma variação" % sound)
		assert_true(str(item["clue_id"]).begins_with("CLUE-C1-"), "%s: id de pista" % sound)
		assert_true(str(item["subtitle_key"]).begins_with("clue.c1_"), "%s: chave de legenda" % sound)
		assert_eq(str(item["file"]), sound + "_v1.wav", "%s: nome do arquivo" % sound)


func test_every_item_imports_with_declared_duration_format_and_samples() -> void:
	for item: Variant in _items():
		var d: Dictionary = item as Dictionary
		var file: String = str(d["file"])
		var stream: AudioStreamWAV = _stream(file)
		assert_not_null(stream, "não importou como AudioStreamWAV: " + file)
		if stream == null:
			continue
		assert_almost_eq(stream.get_length(), float(d["duration_s"]), DURATION_TOLERANCE_S, "duração de " + file)
		assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS,
			file + ": formato deve ser PCM 16 bits (o .wav.import tem compress/mode=0)")
		assert_false(stream.stereo, file + ": deve ser mono")
		assert_eq(stream.mix_rate, EXPECTED_SAMPLE_RATE, file + ": taxa de amostragem")
		assert_eq(stream.data.size() / 2, int(d["samples"]), file + ": número de amostras")
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, file + ": fala não repete em loop")


func test_declared_sha256_matches_the_committed_bytes() -> void:
	for item: Variant in _items():
		var d: Dictionary = item as Dictionary
		var file: String = str(d["file"])
		assert_eq(_sha256_hex(CLUES_DIR + file), str(d["sha256"]), "sha256 de " + file)


func test_every_clip_is_under_the_dosage_limit_and_below_peak_ceiling() -> void:
	for item: Variant in _items():
		var d: Dictionary = item as Dictionary
		var file: String = str(d["file"])
		var duration: float = float(d["duration_s"])
		assert_true(duration > 0.0 and duration <= MAX_DURATION_S,
			"%s: %.2f s (limite de %.0f s por item)" % [file, duration, MAX_DURATION_S])
		assert_true(float(d["peak_dbfs"]) <= PEAK_LIMIT_DBFS,
			"%s: pico %.2f dBFS acima de %.1f" % [file, float(d["peak_dbfs"]), PEAK_LIMIT_DBFS])


func test_secretary_has_narrower_band_and_lower_emission_than_conversations() -> void:
	var device: Dictionary = _item(DEVICE_ID)
	assert_false(device.is_empty(), "secretária no manifesto")
	if device.is_empty():
		return
	assert_eq(str(device["setting"]), "device", "secretária é um aparelho")
	assert_eq(str(device["playback"]), "device_3d", "secretária toca como alto-falante pequeno")
	var conv_width: float = 0.0
	var conv_lo: float = INF
	var conv_hi: float = 0.0
	for item: Variant in _items():
		var d: Dictionary = item as Dictionary
		if str(d["setting"]) != "conversation":
			continue
		conv_width = maxf(conv_width, float(d["band_width_hz"]))
		conv_lo = minf(conv_lo, float(d["band_lo_hz"]))
		conv_hi = maxf(conv_hi, float(d["band_hi_hz"]))
		assert_true(float(d["emission_proposal_db"]) > float(device["emission_proposal_db"]),
			"%s: emissão proposta acima da secretária" % str(d["file"]))
	assert_true(conv_width > 0.0, "há conversas para comparar")
	var dev_width: float = float(device["band_width_hz"])
	assert_true(dev_width <= DEVICE_WIDTH_RATIO_LIMIT * conv_width,
		"registro da secretária %.0f Hz contra %.0f Hz da conversa (limite %.2f×)" % [
			dev_width, conv_width, DEVICE_WIDTH_RATIO_LIMIT])
	assert_true(float(device["band_lo_hz"]) > conv_lo, "secretária corta o grave acima do da conversa")
	assert_true(float(device["band_hi_hz"]) < conv_hi, "secretária corta o agudo abaixo do da conversa")


func test_secretary_is_quieter_by_the_declared_device_offset() -> void:
	var device: Dictionary = _item(DEVICE_ID)
	if device.is_empty():
		fail("secretária no manifesto")
		return
	var manifest: Dictionary = _read_manifest()
	var norm: Dictionary = manifest.get("normalization", {}) as Dictionary
	var offset: float = float(norm.get("device_offset_db", 0.0))
	var base: float = float(norm.get("one_shot_rms_dbfs", -24.0))
	assert_almost_eq(float(device["rms_dbfs"]), base + offset, 0.05, "RMS da secretária = referência + offset do aparelho")
