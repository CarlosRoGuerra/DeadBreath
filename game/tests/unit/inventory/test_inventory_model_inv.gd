extends TestCase
## F5-003 (COMPONENT_CONTRACTS §10; TEST_PLAN INV-01..03): InventoryModel L1 com o catálogo real do slice
## (content/data/items/item_catalog.tres). Também cobre uso (check_use e use), cargas parciais da bombinha e o sinal changed.
## Autor: Gameplay Engineer.

const CATALOG: ItemCatalog = preload("res://content/data/items/item_catalog.tres")
const BIG_CAPACITY: int = 20


func _model(capacity: int) -> InventoryModel:
	return InventoryModel.new(capacity, CATALOG)


# INV-01: quantidade nunca negativa.
func test_inv01_remove_alem_do_disponivel_recusa_sem_mudar_estado() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"house_key", 1)
	var before: Dictionary = inv.to_dict()
	assert_false(inv.remove(&"house_key", 2), "remover 2 com 1 disponível é recusado")
	assert_eq(inv.count(&"house_key"), 1, "contagem intacta")
	assert_eq(inv.to_dict(), before, "estado idêntico após a recusa")
	assert_false(inv.remove(&"inhaler", 1), "item sem estoque é recusado")
	assert_false(inv.remove(&"house_key", 0), "zero unidades é recusado")
	assert_true(inv.remove(&"house_key", 1), "remover o disponível funciona")
	assert_eq(inv.count(&"house_key"), 0, "zero depois de remover")
	assert_false(inv.remove(&"house_key", 1), "de zero não remove mais")


func test_inv01_remover_bombinha_respeita_cargas_parciais() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"inhaler", 2)
	inv.use(&"inhaler")
	assert_eq(inv.charges(&"inhaler"), 5, "duas unidades, uma dose usada: 5 cargas")
	assert_eq(inv.count(&"inhaler"), 2, "a unidade parcial ainda conta")
	assert_true(inv.remove(&"inhaler", 1), "tira uma unidade")
	assert_eq(inv.charges(&"inhaler"), 2, "tirou 3 cargas, sobraram 2")
	assert_eq(inv.count(&"inhaler"), 1, "uma unidade parcial restante")
	assert_false(inv.remove(&"inhaler", 2), "não há duas unidades")
	assert_true(inv.remove(&"inhaler", 1), "tira a última")
	assert_eq(inv.charges(&"inhaler"), 0, "nada restou, sem valor negativo")


# INV-02: capacidade respeitada.
func test_inv02_add_aceita_so_o_que_cabe() -> void:
	var inv: InventoryModel = _model(2)
	assert_eq(inv.add(&"house_key", 3), 2, "chave não empilha: só 2 slots, 2 aceitas")
	assert_eq(inv.count(&"house_key"), 2, "contagem após aceitar")
	assert_eq(inv.add(&"house_key", 1), 0, "sem slot livre, nada entra")
	assert_eq(inv.slots_used(), 2, "slots usados = capacidade")


func test_inv02_pilha_da_bombinha_usa_o_espaco_da_ultima_pilha() -> void:
	var inv: InventoryModel = _model(2)
	assert_eq(inv.add(&"inhaler", 5), 4, "2 slots de 2 unidades = 4 aceitas")
	assert_eq(inv.count(&"inhaler"), 4, "quatro unidades")
	assert_eq(inv.add(&"inhaler", 1), 0, "pilhas cheias")
	var single: InventoryModel = _model(1)
	assert_eq(single.add(&"inhaler", 1), 1, "uma unidade no slot")
	assert_eq(single.add(&"inhaler", 1), 1, "a segunda cabe na mesma pilha")
	assert_eq(single.add(&"inhaler", 1), 0, "a terceira não cabe")


func test_inv02_unidade_parcial_deixa_espaco_na_pilha() -> void:
	var inv: InventoryModel = _model(1)
	inv.add(&"inhaler", 1)
	inv.use(&"inhaler")
	assert_eq(inv.count(&"inhaler"), 1, "uma unidade com 2 cargas")
	assert_eq(inv.add(&"inhaler", 1), 1, "a pilha tem lugar para mais uma unidade")
	assert_eq(inv.charges(&"inhaler"), 5, "2 cargas + 3 da nova unidade")


func test_inv02_accept_count_nao_muda_o_estado() -> void:
	var inv: InventoryModel = _model(2)
	var before: Dictionary = inv.to_dict()
	assert_eq(inv.accept_count(&"house_key", 5), 2, "consulta: 2 caberiam")
	assert_eq(inv.accept_count(&"", 1), 0, "item sem nome: 0")
	assert_eq(inv.accept_count(&"nada", 1), 0, "item fora do catálogo: 0")
	assert_eq(inv.to_dict(), before, "consulta não altera nada")


func test_item_fora_do_catalogo_nao_entra() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	assert_eq(inv.add(&"nada", 1), 0, "id desconhecido não entra")
	assert_eq(inv.count(&"nada"), 0, "contagem zero")
	assert_eq(inv.check_use(&"nada"), ItemUseResult.NOT_USABLE, "sem definição não é usável")


# INV-03: serialização idempotente.
func test_inv03_from_dict_de_to_dict_e_idempotente() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"inhaler", 2)
	inv.use(&"inhaler")
	inv.add(&"water", 3)
	inv.add(&"house_key", 1)
	var first: Dictionary = inv.to_dict()
	var copy: InventoryModel = _model(BIG_CAPACITY)
	copy.from_dict(first)
	assert_eq(copy.to_dict(), first, "primeira ida e volta")
	copy.from_dict(copy.to_dict())
	assert_eq(copy.to_dict(), first, "segunda ida e volta não muda nada")
	assert_eq(copy.charges(&"inhaler"), 5, "cargas da bombinha preservadas")


func test_inv03_formato_segue_data_6() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"inhaler", 1)
	var rows: Array = inv.to_dict()["items"]
	assert_eq(rows.size(), 1, "uma linha por item")
	var row: Dictionary = rows[0]
	assert_eq(row["item_id"], "inhaler", "item_id")
	assert_eq(row["quantity"], 1, "quantity (unidades)")
	assert_eq(row["charges"], 3, "charges (cargas totais)")


func test_inv03_from_dict_ignora_desconhecidos_e_zerados() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.from_dict({"items": [
		{"item_id": "nada", "quantity": 1, "charges": 2},
		{"item_id": "water", "quantity": 0, "charges": 0},
		{"item_id": "water", "quantity": 1, "charges": 1},
	]})
	var rows: Array = inv.to_dict()["items"]
	assert_eq(rows.size(), 1, "só a água válida")
	assert_eq(inv.charges(&"water"), 1, "água restaurada")


func test_inv03_from_dict_sem_lista_esvazia() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"water", 2)
	inv.from_dict({})
	assert_eq(inv.count(&"water"), 0, "dado sem a lista deixa o inventário vazio")


# Uso (DATA §4 ItemUseResult; F5-003).
func test_bombinha_usa_tres_vezes_e_esgota() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"inhaler", 1)
	for index: int in 3:
		var result: ItemUseResult = inv.use(&"inhaler")
		assert_true(result.success, "uso %d" % index)
		assert_eq(result.reason, ItemUseResult.OK, "motivo ok")
		assert_eq(result.consumed, 1, "uma carga por uso")
	var empty: ItemUseResult = inv.use(&"inhaler")
	assert_false(empty.success, "sem cargas, não usa")
	assert_eq(empty.reason, ItemUseResult.EMPTY, "motivo empty")
	assert_eq(empty.consumed, 0, "nada consumido")
	assert_eq(inv.count(&"inhaler"), 0, "sem unidades")


func test_itens_sem_uso_recusam_sem_consumir() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"house_key", 1)
	inv.add(&"distraction_can", 1)
	var key_result: ItemUseResult = inv.use(&"house_key")
	assert_eq(key_result.reason, ItemUseResult.NOT_USABLE, "chave não é usável")
	assert_eq(inv.use(&"distraction_can").reason, ItemUseResult.NOT_USABLE, "distração não é usável por Q")
	assert_eq(inv.count(&"house_key"), 1, "chave continua no inventário")
	assert_eq(inv.count(&"distraction_can"), 1, "lata continua no inventário")


func test_agua_consome_uma_unidade() -> void:
	var inv: InventoryModel = _model(BIG_CAPACITY)
	inv.add(&"water", 1)
	assert_eq(inv.check_use(&"water"), ItemUseResult.OK, "água com estoque é usável")
	assert_true(inv.use(&"water").success, "água usada")
	assert_eq(inv.count(&"water"), 0, "a unidade acabou")
	assert_eq(inv.check_use(&"water"), ItemUseResult.EMPTY, "depois, sem estoque")


func test_resultado_de_uso_recusado_e_aceito() -> void:
	var accepted: ItemUseResult = ItemUseResult.new(ItemUseResult.OK, 1)
	assert_true(accepted.success, "ok é sucesso")
	assert_eq(accepted.consumed, 1, "consumiu 1")
	var refused: ItemUseResult = ItemUseResult.new(ItemUseResult.COOLDOWN, 1)
	assert_false(refused.success, "cooldown não é sucesso")
	assert_eq(refused.consumed, 0, "recusa nunca reporta consumo")


func test_sinal_changed_so_quando_o_estado_muda() -> void:
	var inv: InventoryModel = _model(1)
	var count: Array[int] = [0]
	inv.changed.connect(func() -> void: count[0] += 1)
	inv.add(&"house_key", 1)
	assert_eq(count[0], 1, "soma emite")
	inv.add(&"house_key", 1)
	inv.remove(&"house_key", 5)
	inv.use(&"house_key")
	assert_eq(count[0], 1, "recusas não emitem")
	inv.remove(&"house_key", 1)
	assert_eq(count[0], 2, "remoção emite")
	inv.from_dict({"items": [{"item_id": "house_key", "quantity": 1, "charges": 1}]})
	assert_eq(count[0], 2, "carga de estado não emite")


func test_catalogo_do_slice_e_valido() -> void:
	assert_eq(CATALOG.duplicate_ids().size(), 0, "ids únicos")
	assert_eq(CATALOG.items.size(), 4, "bombinha, água, distração e chave")
	assert_eq(CATALOG.get_definition(&"inhaler").charges, 3, "bombinha: 3 cargas por unidade")
	assert_eq(CATALOG.get_definition(&"water").charges, 1, "água: 1 carga")
	assert_true(CATALOG.get_definition(&"water").is_usable(), "água é consumível")
	assert_false(CATALOG.get_definition(&"house_key").is_usable(), "chave não é usável")
	assert_null(CATALOG.get_definition(&"nada"), "id desconhecido devolve null")
