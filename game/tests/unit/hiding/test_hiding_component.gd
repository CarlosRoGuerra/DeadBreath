extends TestCase
## F5-002 (HidingComponent, COMPONENT_CONTRACTS §9): entrar e sair, sinal hidden_changed, recusa de esconderijo ocupado,
## ocultação e abafamento lidos pelo PlayerRoot, e saída forçada quando a IA acha o jogador. Sem PlayerRoot: o componente
## não conhece o jogador (ARC-06). Autor: Gameplay Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")

var _changes: Array = []


func _on_changed(is_hidden: bool, spot: Hideable) -> void:
	_changes.append([is_hidden, spot])


func _scene() -> Dictionary:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hiding: HidingComponent = HidingComponent.new()
	root.add_child(hiding)
	hiding.hidden_changed.connect(_on_changed)
	var spot: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	_changes.clear()
	return {"hiding": hiding, "spot": spot}


func test_entrar_e_sair_muda_o_estado_e_emite_o_sinal() -> void:
	var parts: Dictionary = _scene()
	var hiding: HidingComponent = parts["hiding"] as HidingComponent
	var spot: Hideable = parts["spot"] as Hideable
	assert_false(hiding.is_hidden(), "começa fora")
	hiding.enter(spot)
	assert_true(hiding.is_hidden(), "escondido depois de entrar")
	assert_true(spot.is_occupied(), "o esconderijo fica ocupado")
	assert_eq(_changes.size(), 1, "um sinal ao entrar")
	if _changes.size() == 1:
		assert_true(_changes[0][0] as bool, "sinal: escondido")
		assert_true(_changes[0][1] == spot, "sinal: o esconderijo")
	hiding.exit()
	assert_false(hiding.is_hidden(), "fora depois de sair")
	assert_false(spot.is_occupied(), "o esconderijo fica livre")
	assert_eq(_changes.size(), 2, "um sinal ao sair")
	if _changes.size() == 2:
		assert_false(_changes[1][0] as bool, "sinal: fora")


func test_nao_entra_em_esconderijo_ocupado_nem_duas_vezes() -> void:
	var parts: Dictionary = _scene()
	var hiding: HidingComponent = parts["hiding"] as HidingComponent
	var spot: Hideable = parts["spot"] as Hideable
	spot.occupy()
	hiding.enter(spot)
	assert_false(hiding.is_hidden(), "ocupado por outro: recusa")
	assert_eq(_changes.size(), 0, "recusa não emite sinal")
	spot.vacate()
	hiding.enter(spot)
	hiding.enter(spot)
	assert_eq(_changes.size(), 1, "entrar duas vezes emite um sinal")


func test_sair_sem_esconderijo_nao_faz_nada() -> void:
	var parts: Dictionary = _scene()
	var hiding: HidingComponent = parts["hiding"] as HidingComponent
	hiding.exit()
	assert_eq(_changes.size(), 0, "sem esconderijo, sem sinal")
	assert_almost_eq(hiding.get_concealment(), 0.0, 0.001, "fora: sem ocultação")
	assert_almost_eq(hiding.get_muffle_db(), 0.0, 0.001, "fora: sem abafamento")


func test_ocultacao_e_abafamento_vem_do_esconderijo() -> void:
	var parts: Dictionary = _scene()
	var hiding: HidingComponent = parts["hiding"] as HidingComponent
	var spot: Hideable = parts["spot"] as Hideable
	hiding.enter(spot)
	assert_almost_eq(hiding.get_concealment(), 1.0, 0.001, "guarda-roupa: ocultação total")
	assert_almost_eq(hiding.get_muffle_db(), 6.0, 0.001, "guarda-roupa: abafa 6 dB")
	assert_true(hiding.get_spot() == spot, "o esconderijo atual")


func test_ia_achou_o_jogador_forca_a_saida() -> void:
	var parts: Dictionary = _scene()
	var hiding: HidingComponent = parts["hiding"] as HidingComponent
	var spot: Hideable = parts["spot"] as Hideable
	hiding.enter(spot)
	var found: bool = spot.inspect(&"enemy_observer")
	assert_true(found, "a inspeção acha o jogador escondido")
	assert_false(hiding.is_hidden(), "a saída é forçada")
	assert_false(spot.is_occupied(), "o esconderijo fica livre")
	assert_eq(_changes.size(), 2, "entrada e saída forçada")
	if _changes.size() == 2:
		assert_false(_changes[1][0] as bool, "a última mudança é a saída")
	assert_false(spot.discovered.is_connected(Callable(hiding, &"_on_discovered")), "sem ligação pendente")
