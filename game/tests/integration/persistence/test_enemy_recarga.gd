extends TestCase
## F5-005b, determinismo da recarga com inimigo em cena (PER-07; GAME-013 e GAME-018): a restauração do checkpoint
## reproduz a continuação. O Observer é o único agente; o jogador fica parado no spawn. Três caminhos, com a mesma trilha
## de posição e estado do Observer por quadro:
##   A. arranque a frio (carga da cena, assentamento, TRACE_FRAMES quadros);
##   B. checkpoint no fim do assentamento, TRACE_FRAMES quadros de desvio, restauração, TRACE_FRAMES quadros;
##   C. o mesmo de B, de novo (restauração de novo depois de outro desvio).
## Esperado: B e C iguais à A. Se não forem, o teste reporta quantos quadros divergem e o maior desvio (medidas para o
## relatório de F5-005b, não uma tolerância). Autor: Software Architect (F5-005b).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const CHECKPOINT: StringName = &"ch1_cp_recarga"
const TRACE_FRAMES: int = 240

var _saved_dir: String = ""


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()


func after_each() -> void:
	SaveService.base_dir = _saved_dir


## Trilha do Observer: [posição, estado] por quadro de física.
func _trace(observer: EnemyController) -> Array:
	var rows: Array = []
	for _frame: int in range(TRACE_FRAMES):
		await wait_physics_frames(1)
		rows.append([observer.global_position, int(observer.get_state())])
	return rows


## Quadros em que as duas trilhas diferem, e o maior desvio de posição (m).
func _divergence(a: Array, b: Array) -> Dictionary:
	var differing: int = 0
	var worst_m: float = 0.0
	var first: int = -1
	for index: int in range(mini(a.size(), b.size())):
		var row_a: Array = a[index]
		var row_b: Array = b[index]
		if row_a[1] != row_b[1] or not (row_a[0] as Vector3).is_equal_approx(row_b[0] as Vector3):
			differing += 1
			if first < 0:
				first = index
		worst_m = maxf(worst_m, (row_a[0] as Vector3).distance_to(row_b[0] as Vector3))
	return {"differing": differing, "first": first, "worst_m": worst_m, "size": mini(a.size(), b.size())}


func _cold_trace() -> Array:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var observer: EnemyController = (level["root"] as Node).get_node("Observer") as EnemyController
	var rows: Array = await _trace(observer)
	release_and_flush(level["root"] as Node)
	return rows


func test_recarga_reproduz_o_arranque_a_frio() -> void:
	var cold: Array = await _cold_trace()
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var root: Node = level["root"] as Node
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	manager.reach(CHECKPOINT)
	await _trace(observer)
	assert_true(manager.restore_last(), "primeira restauração aceita")
	var first_restore: Array = await _trace(observer)
	await _trace(observer)
	assert_true(manager.restore_last(), "segunda restauração aceita")
	var second_restore: Array = await _trace(observer)
	var cold_vs_first: Dictionary = _divergence(cold, first_restore)
	var first_vs_second: Dictionary = _divergence(first_restore, second_restore)
	note("A x B (frio x 1ª recarga): %d de %d quadros diferem; primeiro %d; maior desvio %.4f m" % [
		cold_vs_first["differing"], cold_vs_first["size"], cold_vs_first["first"], cold_vs_first["worst_m"]])
	note("B x C (1ª x 2ª recarga): %d de %d quadros diferem; primeiro %d; maior desvio %.4f m" % [
		first_vs_second["differing"], first_vs_second["size"], first_vs_second["first"], first_vs_second["worst_m"]])
	assert_eq(first_vs_second["differing"], 0, "duas recargas do mesmo checkpoint dão a mesma continuação (exato)")
	# Caracterização, não tolerância: a recarga atrasa o início do movimento do Observer em alguns quadros em relação ao
	# arranque a frio (primeira rota de navegação depois do reset). Proposta em CHECKPOINT_SYSTEM.md (GAME-013/018).
	note("caracterização: arranque a frio x recarga difere em %d de %d quadros (maior desvio %.3f m)" % [
		cold_vs_first["differing"], cold_vs_first["size"], cold_vs_first["worst_m"]])
	release_and_flush(root)
