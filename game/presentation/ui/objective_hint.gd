class_name ObjectiveHint
extends CanvasLayer
## ObjectiveHint (L3, F5-004, GDD §13): dica mínima do objetivo ativo, discreta, no canto superior esquerdo.
## Mostra o primeiro objetivo ativo do tipo main que tenha texto (ou, se não há main, o primeiro ativo com texto).
## Sem objetivo ativo com texto, a dica some. Textos: TABLE_PATH, chave "objective.<id>" (pt-BR).
## Liga-se ao ObjectiveManager por manager_path e atualiza em objective_changed e objectives_restored.

const TABLE_PATH: String = "res://content/data/objectives/objectives_pt_br.json"
const LOG_CATEGORY: StringName = &"ui"
const KEY_PREFIX: String = "objective."
const FONT_SIZE: int = 16
const MARGIN_PX: int = 16
const MAIN_KIND: StringName = &"main"

@export var manager_path: NodePath

var _texts: Dictionary = {}
var _warned: Dictionary = {}
var _label: Label = null
var _manager: ObjectiveManager = null


func _ready() -> void:
	layer = 30
	_texts = ObjectiveHint.load_table(TABLE_PATH)
	_label = Label.new()
	_label.position = Vector2(MARGIN_PX, MARGIN_PX)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.visible = false
	add_child(_label)
	_manager = get_node_or_null(manager_path) as ObjectiveManager
	if _manager != null:
		_manager.objective_changed.connect(_on_objective_changed)
		_manager.objectives_restored.connect(refresh)
	refresh()


func _exit_tree() -> void:
	if _manager != null and _manager.objective_changed.is_connected(_on_objective_changed):
		_manager.objective_changed.disconnect(_on_objective_changed)
	if _manager != null and _manager.objectives_restored.is_connected(refresh):
		_manager.objectives_restored.disconnect(refresh)


## Lê a tabela chave -> texto. Arquivo ausente ou inválido: erro no log e tabela vazia (nada aparece).
static func load_table(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		Log.error(LOG_CATEGORY, "tabela de objetivos ausente: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		Log.error(LOG_CATEGORY, "tabela de objetivos inválida (esperado um objeto JSON): %s" % path)
		return {}
	return parsed as Dictionary


## Texto do objetivo, ou "" se não há. Chave sem texto: Log.warn uma vez.
func text_for(objective_id: StringName) -> String:
	var key: String = KEY_PREFIX + String(objective_id)
	if _texts.has(key):
		return str(_texts[key])
	if not _warned.has(key):
		_warned[key] = true
		Log.warn(LOG_CATEGORY, "objetivo sem texto para a chave '%s'" % key)
	return ""


## Texto mostrado agora, ou "" se nada.
func current_text() -> String:
	if _manager == null:
		return ""
	var fallback: String = ""
	for objective_id: StringName in _manager.active_objectives():
		var text: String = text_for(objective_id)
		if text.is_empty():
			continue
		if _manager.kind_of(objective_id) == MAIN_KIND:
			return text
		if fallback.is_empty():
			fallback = text
	return fallback


func refresh() -> void:
	var text: String = current_text()
	_label.text = text
	_label.visible = not text.is_empty()


func get_label_text() -> String:
	return _label.text


func is_hint_visible() -> bool:
	return _label.visible


func _on_objective_changed(_objective_id: StringName, _status: Enums.ObjectiveStatus) -> void:
	refresh()
