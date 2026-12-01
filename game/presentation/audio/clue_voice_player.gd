class_name ClueVoicePlayer
extends Node3D
## ClueVoicePlayer (L3, F5-007b; D5-10): fala de uma pista do capítulo 1 (CLUE-C1-01, C1-03 ou C1-04), tocada
## uma vez por interação ou por área, com a legenda completa pedida direto ao EventBus.
##
## ÁUDIO SÓ DE APRESENTAÇÃO (decisão do Director, GAME-017): não emite NoiseEvent e não passa pelo AcousticWorld. O
## Observer não ouve a conversa roteirizada e não investiga por causa dela. Não há referência a jogador nem a IA.
##
## Carrega o próprio clipe pelo manifesto content/audio/voice_clues/manifest.json (não usa WorldClips nem o router).
## O barramento padrão é Master: a pista é um ponto no mundo, sem sala do ouvinte; o volume relativo vem do RMS do
## arquivo (conversa -24 dBFS, secretária -32 dBFS) mais volume_db.
## Chamadas de play() enquanto a fala toca são ignoradas. Ao terminar, emite finished.

signal finished

const MANIFEST_PATH: String = "res://content/audio/voice_clues/manifest.json"
const VOICE_DIR: String = "res://content/audio/voice_clues/"
const LOG_CATEGORY: StringName = &"audio"
## Mínimo de exibição da legenda (o mesmo de AcousticWorld: SUBTITLE_MIN_DURATION_S).
const SUBTITLE_MIN_DURATION_S: float = 1.5

## Identificador do clipe no manifesto (ex.: voice_clue_c1_03_bianca).
@export var clue_sound_id: StringName = &""
## Chave da legenda na tabela (ex.: clue.c1_03). Se vazia, usa a do manifesto.
@export var subtitle_key: StringName = &""
## Ajuste de volume relativo ao arquivo, em dB.
@export var volume_db: float = 0.0
## Barramento de saída. Master por padrão (ver o cabeçalho).
@export var bus: StringName = &"Master"

## Cache por processo: manifesto lido uma vez (sound_id -> entrada). Os streams são imutáveis.
static var _manifest_cache: Dictionary = {}

var _entry: Dictionary = {}
var _stream: AudioStreamWAV = null
var _player: AudioStreamPlayer3D = null
var _playing: bool = false


func _ready() -> void:
	_load_clip()


## Clipe carregado e pronto para tocar.
func is_ready_to_play() -> bool:
	return _stream != null


func is_playing() -> bool:
	return _playing


## Duração do clipe em segundos (0 se não carregou).
func clip_duration() -> float:
	return float(_entry.get("duration_s", 0.0))


## Chave de legenda efetiva (a exportada, ou a do manifesto).
func effective_subtitle_key() -> StringName:
	if subtitle_key != &"":
		return subtitle_key
	return StringName(str(_entry.get("subtitle_key", "")))


## Toca a fala e pede a legenda. Retorna true se começou a tocar. Ignorada enquanto toca ou sem clipe.
func play() -> bool:
	if _playing:
		return false
	if _stream == null:
		_load_clip()
	if _stream == null:
		return false
	var key: StringName = effective_subtitle_key()
	if _player == null:
		_player = AudioStreamPlayer3D.new()
		_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		add_child(_player)
		_player.finished.connect(_on_player_finished)
	_player.stream = _stream
	_player.volume_db = volume_db
	_player.bus = bus
	_player.play()
	_playing = true
	if key != &"":
		EventBus.subtitle_requested.emit(key, maxf(clip_duration(), SUBTITLE_MIN_DURATION_S))
	return true


## Interrompe a fala (sem sinal finished, porque não terminou).
func stop() -> void:
	if _player != null:
		_player.stop()
	_playing = false


func _on_player_finished() -> void:
	_playing = false
	finished.emit()


## Carrega o manifesto e o stream do clipe. Id desconhecido: Log.error e nada toca.
func _load_clip() -> void:
	if clue_sound_id == &"":
		Log.error(LOG_CATEGORY, "ClueVoicePlayer '%s' sem clue_sound_id" % name)
		return
	if not _manifest_has_loaded():
		Log.error(LOG_CATEGORY, "manifesto das pistas ausente ou inválido: %s" % MANIFEST_PATH)
		return
	var entries: Dictionary = _manifest_cache[MANIFEST_PATH]
	if not entries.has(String(clue_sound_id)):
		Log.error(LOG_CATEGORY, "pista de voz desconhecida: '%s'" % String(clue_sound_id))
		return
	_entry = entries[String(clue_sound_id)]
	_stream = load(VOICE_DIR + str(_entry["file"])) as AudioStreamWAV
	if _stream == null:
		Log.error(LOG_CATEGORY, "pista de voz não importou: %s" % str(_entry["file"]))
		_entry = {}


func _manifest_has_loaded() -> bool:
	if _manifest_cache.has(MANIFEST_PATH):
		return not (_manifest_cache[MANIFEST_PATH] as Dictionary).is_empty()
	var file: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		_manifest_cache[MANIFEST_PATH] = {}
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	var entries: Dictionary = {}
	if parsed is Dictionary:
		var files: Variant = (parsed as Dictionary).get("files", [])
		if files is Array:
			for raw: Variant in files:
				if raw is Dictionary:
					var item: Dictionary = raw
					entries[str(item.get("sound_id", ""))] = item
	_manifest_cache[MANIFEST_PATH] = entries
	return not entries.is_empty()
