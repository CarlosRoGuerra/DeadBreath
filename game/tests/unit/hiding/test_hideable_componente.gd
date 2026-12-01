extends TestCase
## F5-002 (Hideable, COMPONENT_CONTRACTS §9; ENM-INV-2; AI-06): API do esconderijo sem mundo de física. Cobre ocupação,
## inspeção (achou ou não, sem vazar a ocupação para o chamador além do bool), grupo, meta persist_id e os valores
## greybox das três cenas. Autor: Gameplay Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")

var _found_signals: int = 0
var _last_enemy: StringName = &""


func _on_discovered(by_enemy_id: StringName) -> void:
	_found_signals += 1
	_last_enemy = by_enemy_id


func test_cenas_tem_os_tipos_do_slice() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var wardrobe: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	var bed: Hideable = Fx.spawn_hideable(root, &"under_bed", Vector3.ZERO, &"hide_b")
	var behind: Hideable = Fx.spawn_hideable(root, &"behind_furniture", Vector3.ZERO, &"hide_c")
	assert_eq(wardrobe.hide_type, &"wardrobe", "guarda-roupa")
	assert_eq(bed.hide_type, &"under_bed", "debaixo da cama")
	assert_eq(behind.hide_type, &"behind_furniture", "atrás de móvel")


func test_valores_greybox_de_protecao_e_ruido() -> void:
	# Números propostos no relatório da F5-002 (STEALTH_SYSTEM §2.1 e DATA_STRUCTURES §2.1).
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var wardrobe: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	var bed: Hideable = Fx.spawn_hideable(root, &"under_bed", Vector3.ZERO, &"hide_b")
	var behind: Hideable = Fx.spawn_hideable(root, &"behind_furniture", Vector3.ZERO, &"hide_c")
	assert_almost_eq(wardrobe.visual_protection, 1.0, 0.001, "guarda-roupa: proteção total")
	assert_almost_eq(wardrobe.muffle_db, 6.0, 0.001, "guarda-roupa: abafa 6 dB")
	assert_almost_eq(wardrobe.enter_noise_db, 55.0, 0.001, "guarda-roupa: entrada 55 dB")
	assert_almost_eq(bed.visual_protection, 0.85, 0.001, "debaixo da cama: 0,85")
	assert_almost_eq(bed.muffle_db, 3.0, 0.001, "debaixo da cama: abafa 3 dB")
	assert_almost_eq(bed.enter_noise_db, 40.0, 0.001, "debaixo da cama: entrada 40 dB")
	assert_almost_eq(behind.visual_protection, 0.7, 0.001, "atrás de móvel: 0,7")
	assert_almost_eq(behind.muffle_db, 4.0, 0.001, "atrás de móvel: abafa 4 dB")
	assert_almost_eq(behind.enter_noise_db, 45.0, 0.001, "atrás de móvel: entrada 45 dB")


func test_grupo_hideable_e_meta_persist_id() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_quarto")
	assert_true(hideable.is_in_group(&"hideable"), "grupo hideable")
	assert_true(hideable.has_meta(&"persist_id"), "meta persist_id")
	assert_eq(StringName(str(hideable.get_meta(&"persist_id"))), &"hide_quarto", "meta com o id dado")


func test_ocupacao_entra_uma_vez_e_sai() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	assert_false(hideable.is_occupied(), "começa livre")
	assert_true(hideable.occupy(), "primeira entrada")
	assert_true(hideable.is_occupied(), "ocupado depois da entrada")
	assert_false(hideable.occupy(), "segunda entrada recusada")
	hideable.vacate()
	assert_false(hideable.is_occupied(), "livre depois da saída")
	hideable.vacate()
	assert_false(hideable.is_occupied(), "sair de um esconderijo livre não faz nada")


func test_inspecao_sem_ocupante_nao_acha_e_nao_emite() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	_found_signals = 0
	assert_false(hideable.inspect(&"enemy_observer"), "vazio: não acha")
	assert_eq(_found_signals, 0, "vazio: sem sinal")


func test_inspecao_com_ocupante_acha_e_emite_discovered() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	hideable.discovered.connect(_on_discovered)
	hideable.occupy()
	_found_signals = 0
	assert_true(hideable.inspect(&"enemy_observer"), "ocupado: acha")
	assert_eq(_found_signals, 1, "um sinal discovered")
	assert_eq(_last_enemy, &"enemy_observer", "o sinal leva o id do inimigo")


func test_inspecao_nao_inspecionavel_nunca_acha() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	hideable.inspectable = false
	hideable.occupy()
	assert_false(hideable.inspect(&"enemy_observer"), "inspectable falso: não acha")


func test_interacao_pede_ao_ator_e_nao_mexe_na_ocupacao() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3.ZERO, &"hide_a")
	var actor: FakeHideActor = Fx.spawn_fake_actor(root)
	var context: InteractionContext = InteractionContext.new()
	context.actor = actor
	hideable.interact(context)
	assert_eq(actor.requests, 1, "o ator recebe um pedido de esconderijo")
	assert_true(actor.last_spot == hideable, "o pedido leva o esconderijo")
	assert_false(hideable.is_occupied(), "quem decide entrar é o ator, não o esconderijo")


func test_pontos_de_posicao_do_esconderijo() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(2.0, 0.0, 3.0), &"hide_a")
	assert_true(hideable.get_approach_position().is_equal_approx(Vector3(2.0, 0.0, 3.0)), "aproximação na origem")
	assert_true(hideable.get_hide_position().is_equal_approx(Vector3(2.0, 0.0, 2.55)), "ponto escondido dentro (HidePoint)")
