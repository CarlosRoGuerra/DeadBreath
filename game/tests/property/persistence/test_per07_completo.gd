extends TestCase
## F5-005c, PER-07 completo (TEST_PLAN §2.6; DATA_STRUCTURES §6.1):
##   - ponto (b) da fisiologia: cooldown de tosse ativo com a stamina esgotada. A sequência natural de
##     tests/property/persistence/test_per07_reproducao.gd não o alcança (a tosse e a exaustão não coincidem nela), então
##     o estado inicial é PREPARADO por from_dict: pega-se um quadro com a stamina esgotada e põe-se o cooldown de tosse ativo;
##   - BreathEmitter (DATA §6.1: fase, próximo evento, período, abafamento): ida e volta e continuação idênticas;
##   - PlayerThreatMonitor (DATA §6.1: última perseguição vista e sons de inimigo da janela): ida e volta e continuação.
## Em todos: a comparação é do to_dict, quadro a quadro, depois da restauração no meio do caminho. Autor: Software Architect.

const DIR: String = "res://content/data/physiology/"
const STEP_S: float = 1.0 / 60.0
const TOTAL_STEPS: int = 3600
const SAVE_STEP: int = 900
const RUN_BLOCK: int = 600
const SEED: int = 777
const PREPARED_COOLDOWN_S: float = 3.0
const CHECK_OFFSET: int = 60


func _physio(saved: Dictionary) -> PhysiologyComponent:
	var physio: PhysiologyComponent = PhysiologyComponent.new()
	physio.stamina_config = load(DIR + "stamina_config.tres") as StaminaConfig
	physio.stress_config = load(DIR + "stress_config.tres") as StressConfig
	physio.respiratory_config = load(DIR + "respiratory_config.tres") as RespiratoryConfig
	physio.coupling_config = load(DIR + "coupling_config.tres") as CouplingConfig
	physio.rng_seed = SEED
	add_child_autofree(physio)
	if not saved.is_empty():
		physio.from_dict(saved)
	return physio


func _inputs(step: int) -> PhysiologyInputs:
	var inputs: PhysiologyInputs = PhysiologyInputs.new()
	var running: bool = (step / RUN_BLOCK) % 2 == 0
	inputs.exertion = 1.0 if running else 0.0
	inputs.gait = Enums.Gait.SPRINT if running else Enums.Gait.IDLE
	inputs.is_resting = not running
	return inputs


func _breath(saved: Dictionary) -> BreathEmitter:
	var breath: BreathEmitter = BreathEmitter.new()
	add_child_autofree(breath)
	if not saved.is_empty():
		breath.from_dict(saved)
	return breath


func _monitor(saved: Dictionary) -> PlayerThreatMonitor:
	var monitor: PlayerThreatMonitor = PlayerThreatMonitor.new()
	add_child_autofree(monitor)
	if not saved.is_empty():
		monitor.from_dict(saved)
	return monitor


# ---- Ponto (b) da fisiologia ----

func test_per07_ponto_b_cooldown_de_tosse_com_exaustao_por_estado_preparado() -> void:
	var natural: PhysiologyComponent = _physio({})
	var exhausted_state: Dictionary = {}
	var exhausted_at: int = -1
	for step: int in range(TOTAL_STEPS):
		natural.step(STEP_S, _inputs(step))
		var state: Dictionary = natural.to_dict()
		var stamina: Dictionary = state["stamina"]
		if bool(stamina["exhausted"]):
			exhausted_state = state
			exhausted_at = step
			break
	assert_true(exhausted_at >= 0, "a sequência natural esgota a stamina")
	if exhausted_at < 0:
		return
	var prepared: Dictionary = exhausted_state.duplicate(true)
	var respiratory: Dictionary = prepared["respiratory"]
	respiratory["cough_cooldown_remaining"] = PREPARED_COOLDOWN_S
	prepared["respiratory"] = respiratory
	var continuous: PhysiologyComponent = _physio(prepared)
	var stream: Array[Dictionary] = []
	for offset: int in range(SAVE_STEP):
		continuous.step(STEP_S, _inputs(exhausted_at + 1 + offset))
		stream.append(continuous.to_dict())
	var point: Dictionary = stream[CHECK_OFFSET]
	var at_point: Dictionary = point["respiratory"]
	var at_stamina: Dictionary = point["stamina"]
	assert_true(float(at_point["cough_cooldown_remaining"]) > 0.0, "no ponto de salvamento, o cooldown de tosse está ativo")
	assert_true(bool(at_stamina["exhausted"]), "no ponto de salvamento, a stamina está esgotada")
	var restored: PhysiologyComponent = _physio(point)
	var mismatches: int = 0
	var first: int = -1
	for offset: int in range(CHECK_OFFSET + 1, SAVE_STEP):
		restored.step(STEP_S, _inputs(exhausted_at + 1 + offset))
		if restored.to_dict() != stream[offset]:
			mismatches += 1
			if first < 0:
				first = offset
	assert_eq(mismatches, 0, "continuação a partir do ponto (b): quadros divergentes (primeiro %d)" % first)
	var restored_fields: Dictionary = restored.to_dict()
	assert_eq(restored_fields["rng_state"], stream[SAVE_STEP - 1]["rng_state"], "o RNG termina igual ao da execução contínua")


# ---- BreathEmitter ----

func test_per07_respiracao_ida_e_volta_e_continuacao() -> void:
	var physio: PhysiologyComponent = _physio({})
	var breath: BreathEmitter = _breath({})
	var stream: Array[Dictionary] = []
	var saved_breath: Dictionary = {}
	var saved_physio: Dictionary = {}
	for step: int in range(TOTAL_STEPS):
		physio.step(STEP_S, _inputs(step))
		breath.step(STEP_S, physio.get_snapshot())
		stream.append(breath.to_dict())
		if step == SAVE_STEP:
			saved_breath = breath.to_dict()
			saved_physio = physio.to_dict()
	var breath_back: BreathEmitter = _breath(saved_breath)
	assert_true(breath_back.to_dict() == saved_breath, "ida e volta da respiração: campo a campo")
	var physio_back: PhysiologyComponent = _physio(saved_physio)
	var mismatches: int = 0
	var first: int = -1
	for step: int in range(SAVE_STEP + 1, TOTAL_STEPS):
		physio_back.step(STEP_S, _inputs(step))
		breath_back.step(STEP_S, physio_back.get_snapshot())
		if breath_back.to_dict() != stream[step]:
			mismatches += 1
			if first < 0:
				first = step
	assert_eq(mismatches, 0, "continuação da respiração: quadros divergentes (primeiro %d)" % first)


# ---- PlayerThreatMonitor ----

func _heard(enemy: bool, sound: StringName, db: float) -> PlayerHeardNoise:
	var heard: PlayerHeardNoise = PlayerHeardNoise.new()
	heard.category = Enums.NoiseCategory.VOICE
	heard.perceived_db = db
	heard.source_is_enemy = enemy
	heard.sound_id = sound
	return heard


## Um quadro do monitor: sons nos quadros marcados, depois o passo. O mesmo roteiro serve às duas execuções.
func _monitor_tick(monitor: PlayerThreatMonitor, step: int) -> void:
	if step % 240 == 17:
		monitor.receive_heard(_heard(true, &"voice_talk", 60.0))
	if step % 500 == 3:
		monitor.receive_heard(_heard(false, &"door", 52.0))
	monitor.step(STEP_S)


func test_per07_ameaca_ida_e_volta_e_continuacao() -> void:
	var monitor: PlayerThreatMonitor = _monitor({})
	var stream: Array[Dictionary] = []
	var saved: Dictionary = {}
	for step: int in range(TOTAL_STEPS):
		_monitor_tick(monitor, step)
		stream.append(monitor.to_dict())
		if step == SAVE_STEP:
			saved = monitor.to_dict()
	var back: PlayerThreatMonitor = _monitor(saved)
	assert_true(back.to_dict() == saved, "ida e volta do monitor de ameaça: campo a campo")
	var mismatches: int = 0
	var first: int = -1
	for step: int in range(SAVE_STEP + 1, TOTAL_STEPS):
		_monitor_tick(back, step)
		if back.to_dict() != stream[step]:
			mismatches += 1
			if first < 0:
				first = step
	assert_eq(mismatches, 0, "continuação do monitor de ameaça: quadros divergentes (primeiro %d)" % first)
