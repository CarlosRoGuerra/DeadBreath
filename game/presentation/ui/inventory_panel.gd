class_name InventoryPanel
extends CanvasLayer
## InventoryPanel (L3, F5-003, UI mínima): lista do inventário do jogador (unidades e cargas) e o botão Usar do item
## selecionado. Segue o estilo do PauseMenu: CanvasLayer, textos em pt-BR, botões criados em código.
## Encontra o jogador pelo grupo "player" (não depende da posição do nó na cena) e só usa a API pública dele:
## get_inventory() e use_item(). Aberto: solta o mouse (set_mouse_captured) e ouve inventory_changed.
## Não tem tecla própria: a ação de abrir ainda não existe no project.godot (ver relatório F5-003).

const LAYER: int = 70
const PANEL_POSITION: Vector2 = Vector2(48.0, 48.0)
const TITLE_TEXT: String = "Inventário"
const EMPTY_TEXT: String = "Nenhum item."
const USE_TEXT: String = "Usar"
const CLOSE_TEXT: String = "Fechar"
const UNITS_PREFIX: String = " x"
const CHARGES_SUFFIX: String = " doses"
const USED_TEXT: String = "Usado."
const UNSELECTED_TEXT: String = "Selecione um item."

## Nome exibido por id. Provisório: a tabela de textos de itens ainda não existe (DATA §4 usa name_key).
const NAMES: Dictionary = {
	&"inhaler": "Bombinha",
	&"water": "Água",
	&"distraction_can": "Lata (distração)",
	&"house_key": "Chave de casa",
}
## Texto do motivo de recusa (ItemUseResult.reason; &"no_doses" é o nome do sinal de PlayerRoot).
const REASON_TEXTS: Dictionary = {
	&"empty": "Sem doses.",
	&"no_doses": "Sem doses.",
	&"cooldown": "Ainda em cooldown.",
	&"no_profile": "Bombinha sem perfil.",
	&"not_usable": "Este item não pode ser usado agora.",
}

var _list: VBoxContainer = null
var _use_button: Button = null
var _status: Label = null
var _player: PlayerRoot = null
var _selected: StringName = &""
var _listening: bool = false


func _ready() -> void:
	layer = LAYER
	var background: ColorRect = ColorRect.new()
	background.color = Color(0.0, 0.0, 0.0, 0.6)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var column: VBoxContainer = VBoxContainer.new()
	column.position = PANEL_POSITION
	add_child(column)
	var title: Label = Label.new()
	title.text = TITLE_TEXT
	column.add_child(title)
	_list = VBoxContainer.new()
	column.add_child(_list)
	_status = Label.new()
	_status.text = UNSELECTED_TEXT
	column.add_child(_status)
	_use_button = Button.new()
	_use_button.text = USE_TEXT
	_use_button.pressed.connect(use_selected)
	column.add_child(_use_button)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	column.add_child(close_button)
	visible = false


func _exit_tree() -> void:
	_stop_listening()


func is_open() -> bool:
	return visible


## Abre o painel: solta o mouse, reconstrói a lista e passa a ouvir o inventário.
func open() -> void:
	visible = true
	_start_listening()
	refresh()
	if _player != null:
		_player.set_mouse_captured(false)


func close() -> void:
	visible = false
	_stop_listening()
	if _player != null:
		_player.set_mouse_captured(true)


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## Ação "inventory" (Tab por padrão, remapeável; D5-07, Director na F5-007): abre e fecha o painel.
const TOGGLE_ACTION: StringName = &"inventory"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(TOGGLE_ACTION) and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


## Reconstrói a lista a partir do inventário do jogador: um botão por item com unidades > 0.
func refresh() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var inventory: InventoryComponent = _inventory()
	if inventory == null or inventory.catalog == null:
		_add_label(EMPTY_TEXT)
		return
	var shown: int = 0
	for definition: ItemDefinition in inventory.catalog.items:
		if definition == null:
			continue
		var units: int = inventory.get_count(definition.id)
		if units <= 0:
			continue
		shown += 1
		_add_item_button(definition, units, inventory.get_doses(definition.id))
	if shown == 0:
		_add_label(EMPTY_TEXT)


## Seleciona o item da lista (clique). Sem item em estoque, a seleção fica vazia.
func select_item(item_id: StringName) -> void:
	_selected = item_id
	_status.text = ""


func get_selected() -> StringName:
	return _selected


## Usa o item selecionado pelo caminho do jogador (PlayerRoot.use_item). Sem seleção, não faz nada.
func use_selected() -> ItemUseResult:
	if _selected.is_empty():
		_status.text = UNSELECTED_TEXT
		return ItemUseResult.new(ItemUseResult.NOT_USABLE, 0)
	if _player == null:
		_bind_player()
	if _player == null:
		_status.text = UNSELECTED_TEXT
		return ItemUseResult.new(ItemUseResult.NOT_USABLE, 0)
	var result: ItemUseResult = _player.use_item(_selected)
	_status.text = USED_TEXT if result.success else reason_text(result.reason)
	refresh()
	return result


func get_status_text() -> String:
	return _status.text if _status != null else ""


## Textos dos botões de item, na ordem da lista (para teste e depuração).
func get_item_texts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for child: Node in _list.get_children():
		if child is Button:
			out.append((child as Button).text)
	return out


func get_use_button() -> Button:
	return _use_button


## Nome exibido de um item (tabela provisória, NAMES).
static func display_name(item_id: StringName) -> String:
	return str(NAMES.get(item_id, str(item_id)))


static func reason_text(reason: StringName) -> String:
	return str(REASON_TEXTS.get(reason, str(reason)))


func _add_item_button(definition: ItemDefinition, units: int, charges: int) -> void:
	var button: Button = Button.new()
	var text: String = display_name(definition.id) + UNITS_PREFIX + str(units)
	if definition.is_usable() and definition.charges > 1:
		text += " (%d%s)" % [charges, CHARGES_SUFFIX]
	button.text = text
	button.pressed.connect(select_item.bind(definition.id))
	_list.add_child(button)


func _add_label(text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	_list.add_child(label)


func _inventory() -> InventoryComponent:
	if _player == null:
		_bind_player()
	if _player == null:
		return null
	return _player.get_inventory()


## Acha o jogador pelo grupo "player". Sem jogador na árvore, fica sem vínculo (o painel não faz nada).
func _bind_player() -> void:
	if not is_inside_tree():
		return
	_player = get_tree().get_first_node_in_group(PlayerRoot.PLAYER_GROUP) as PlayerRoot


func _start_listening() -> void:
	if _listening:
		return
	if _player == null:
		_bind_player()
	if _player == null:
		return
	_player.get_inventory().inventory_changed.connect(refresh)
	_listening = true


func _stop_listening() -> void:
	if not _listening:
		return
	if _player != null and is_instance_valid(_player):
		var inventory: InventoryComponent = _player.get_inventory()
		if inventory != null and inventory.inventory_changed.is_connected(refresh):
			inventory.inventory_changed.disconnect(refresh)
	_listening = false
