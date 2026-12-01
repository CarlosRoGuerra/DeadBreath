extends TestCase
## F2-005 (InventoryModel L1), migrado para a API da F5-003 (COMPONENT_CONTRACTS §10): contagem em cargas por item.
## Bombinha = 3 cargas por unidade; água = 1 carga por unidade. As mesmas asserções de comportamento da F2 (doses
## nunca negativas, unidades inválidas sem efeito, ida e volta de estado), agora com add, count, charges e use.
## Autor: Gameplay Engineer (F2-005; migração F5-003).

const CATALOG: ItemCatalog = preload("res://content/data/items/item_catalog.tres")
const CAPACITY: int = 10


func test_bombinha_vale_tres_doses_por_unidade() -> void:
	var inv: InventoryModel = InventoryModel.new(CAPACITY, CATALOG)
	assert_eq(inv.add(&"inhaler", 1), 1, "uma unidade de bombinha entra")
	assert_eq(inv.charges(&"inhaler"), 3, "uma unidade de bombinha tem 3 doses")
	inv.add(&"inhaler", 2)
	assert_eq(inv.count(&"inhaler"), 3, "três unidades no total")
	assert_eq(inv.charges(&"inhaler"), 9, "três unidades somam 9 doses")


func test_item_sem_entrada_vale_uma_dose() -> void:
	var inv: InventoryModel = InventoryModel.new(CAPACITY, CATALOG)
	assert_eq(inv.add(&"water", 2), 2, "água: 1 carga por unidade")
	assert_eq(inv.charges(&"water"), 2, "contagem de cargas da água")


func test_consumir_dose_nao_fica_negativo() -> void:
	var inv: InventoryModel = InventoryModel.new(CAPACITY, CATALOG)
	assert_eq(inv.use(&"inhaler").reason, ItemUseResult.EMPTY, "sem doses não consome")
	assert_eq(inv.charges(&"inhaler"), 0, "continua zero")
	inv.add(&"inhaler", 1)
	for index: int in 3:
		assert_true(inv.use(&"inhaler").success, "consome dose %d" % index)
	assert_eq(inv.use(&"inhaler").reason, ItemUseResult.EMPTY, "a quarta não existe")
	assert_eq(inv.charges(&"inhaler"), 0, "nunca negativo")


func test_unidades_invalidas_nao_mudam_nada() -> void:
	var inv: InventoryModel = InventoryModel.new(CAPACITY, CATALOG)
	assert_eq(inv.add(&"inhaler", 0), 0, "zero unidades")
	assert_eq(inv.add(&"inhaler", -2), 0, "unidades negativas")
	assert_eq(inv.add(&"", 1), 0, "item sem nome")
	assert_eq(inv.charges(&"inhaler"), 0, "nada entrou")


func test_serializacao_round_trip() -> void:
	var inv: InventoryModel = InventoryModel.new(CAPACITY, CATALOG)
	inv.add(&"inhaler", 2)
	inv.add(&"water", 1)
	inv.use(&"inhaler")
	var copy: InventoryModel = InventoryModel.new(CAPACITY, CATALOG)
	copy.from_dict(inv.to_dict())
	assert_eq(copy.charges(&"inhaler"), 5, "cargas da bombinha")
	assert_eq(copy.charges(&"water"), 1, "cargas da água")
	assert_eq(copy.to_dict(), inv.to_dict(), "estado igual após a ida e volta")
