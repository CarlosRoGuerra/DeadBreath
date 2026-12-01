extends TestCase
## F5-007b (D5-10): legendas das pistas do capítulo 1 em content/data/subtitles/subtitles_pt_br.json, chaves clue.c1_01,
## clue.c1_03 e clue.c1_04. A fala completa, no formato "[Falante] texto" (uma linha por falante). Confere que as três
## chaves existem, que cada falante da legenda é o falante declarado no manifesto de voice_clues, que cada fala é
## curta o bastante para a UI (até 3 linhas) e que a chave do manifesto aponta para uma entrada da tabela.
## Autor: Audio Engineer (F5-007b).

const TABLE_PATH: String = "res://content/data/subtitles/subtitles_pt_br.json"
const MANIFEST_PATH: String = "res://content/audio/voice_clues/manifest.json"
const CLUE_KEYS: Array[String] = ["clue.c1_01", "clue.c1_03", "clue.c1_04"]
const MAX_LINE_CHARS: int = 72
const MAX_LINES: int = 2


func _table() -> Dictionary:
	return Subtitles.load_table(TABLE_PATH)


func _manifest_files() -> Array:
	var file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		var files: Variant = (parsed as Dictionary).get("files", [])
		if files is Array:
			return files
	return []


func _speakers_in(text: String) -> Array[String]:
	var out: Array[String] = []
	for line: String in text.split("\n"):
		var close: int = line.find("]")
		if line.begins_with("[") and close > 1:
			out.append(line.substr(1, close - 1))
	return out


func test_three_clue_keys_have_text() -> void:
	var table: Dictionary = _table()
	assert_false(table.is_empty(), "a tabela carrega")
	for key: String in CLUE_KEYS:
		assert_true(table.has(key), "%s existe na tabela" % key)
		if table.has(key):
			assert_false(str(table[key]).strip_edges().is_empty(), "%s tem texto" % key)


func test_each_line_is_speaker_then_text() -> void:
	var table: Dictionary = _table()
	for key: String in CLUE_KEYS:
		if not table.has(key):
			continue
		var text: String = str(table[key])
		var lines: PackedStringArray = text.split("\n")
		assert_true(lines.size() >= 1 and lines.size() <= MAX_LINES, "%s: %d linha(s)" % [key, lines.size()])
		for line: String in lines:
			var close: int = line.find("] ")
			assert_true(line.begins_with("[") and close > 1 and line.length() > close + 2,
				"%s: linha no formato [Falante] texto: %s" % [key, line])
			assert_true(line.length() <= MAX_LINE_CHARS, "%s: linha de %d caracteres" % [key, line.length()])


func test_speakers_match_the_manifest_of_voice_clues() -> void:
	var table: Dictionary = _table()
	var by_key: Dictionary = {}
	for raw: Variant in _manifest_files():
		var d: Dictionary = raw as Dictionary
		by_key[str(d["subtitle_key"])] = d
	assert_eq(by_key.size(), CLUE_KEYS.size(), "três entradas do manifesto apontam para legenda")
	for key: String in CLUE_KEYS:
		assert_true(by_key.has(key), "%s tem entrada no manifesto de voice_clues" % key)
		if not (by_key.has(key) and table.has(key)):
			continue
		var declared: Array[String] = []
		for who: Variant in (by_key[key] as Dictionary)["speakers"]:
			declared.append(str(who))
		var shown: Array[String] = _speakers_in(str(table[key]))
		assert_eq(shown.size(), declared.size(), "%s: quantidade de falantes" % key)
		for who: String in declared:
			assert_true(shown.has(who), "%s: falante %s aparece na legenda" % [key, who])


func test_clue_lines_do_not_use_the_observer_prefix() -> void:
	var table: Dictionary = _table()
	for key: String in CLUE_KEYS:
		if table.has(key):
			assert_false(str(table[key]).begins_with("[Observador]"), "%s não é do Observer" % key)
