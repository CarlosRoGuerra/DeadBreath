extends TestCase
## F5-005b, PER-07 (TEST_PLAN §2.6; DATA_STRUCTURES §6.1): a fisiologia salva no meio de uma sequência reproduz a execução
## contínua. Uma execução contínua é gravada quadro a quadro, com a bombinha usada no início. Dois pontos:
##   (a) tosse agendada (aviso em curso), com a bombinha em recarga;
##   (b) cooldown de tosse ativo com stamina esgotada: NÃO alcançado por esta sequência (a tosse e a exaustão não coincidem).
##       Coberto por tests/property/persistence/test_per07_completo.gd (estado preparado por from_dict, F5-005c).
## Em cada ponto: o estado restaurado é conferido campo a campo com DATA §6.1 e depois a continuação, com as mesmas entradas,
## é comparada quadro a quadro com a execução contínua (exata, inclusive o RNG). A respiração (BreathEmitter) e o monitor de
## ameaça não são componentes deste teste (o nível cobre o ida e volta deles, PER-01). Autor: Software Architect (F5-005b).

const DIR: String = "res://content/data/physiology/"
const STEP_S: float = 1.0 / 60.0
const TOTAL_STEPS: int = 36000
const CONTINUE_STEPS: int = 900
const RUN_BLOCK: int = 900
const SEED: int = 777

## Campos de DATA §6.1 da fisiologia: [seção, campo].
const FIELDS: Array = [
	["stamina", "value"], ["stamina", "exhausted"], ["stamina", "regen_delay_remaining"],
	["stress", "value"], ["stress", "time_since_threat"],
	["respiratory", "severity"], ["respiratory", "exertion_ema"], ["respiratory", "state"],
	["respiratory", "state_dwell"], ["respiratory", "peak_severity"], ["respiratory", "pending_cough_in"],
	["respiratory", "cough_cooldown_remaining"], ["respiratory", "relief_strength"],
	["respiratory", "relief_remaining"], ["respiratory", "reduction_remaining"],
	["respiratory", "medication_cooldown_remaining"], ["respiratory", "consumable_effects"],
]


func _make(saved: Dictionary) -> PhysiologyComponent:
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


## Entradas do quadro: blocos longos de corrida e de repouso, para a stamina esgotar e a tosse vir.
func _inputs(step: int) -> PhysiologyInputs:
	var inputs: PhysiologyInputs = PhysiologyInputs.new()
	var running: bool = (step / RUN_BLOCK) % 2 == 0
	inputs.exertion = 1.0 if running else 0.0
	inputs.gait = Enums.Gait.SPRINT if running else Enums.Gait.IDLE
	inputs.is_resting = not running
	return inputs


func _field_mismatches(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var wrong: PackedStringArray = PackedStringArray()
	for pair: Array in FIELDS:
		var section: String = pair[0]
		var key: String = pair[1]
		var left: Dictionary = a[section]
		var right: Dictionary = b[section]
		if not left.has(key) or not right.has(key):
			wrong.append("%s.%s ausente" % [section, key])
		elif left[key] != right[key]:
			wrong.append("%s.%s: %s != %s" % [section, key, str(left[key]), str(right[key])])
	if (a["rng_state"]) != (b["rng_state"]):
		wrong.append("rng_state")
	return wrong


func test_per07_tosse_agendada_e_cooldown_reproduzem_a_continuacao() -> void:
	var medication: MedicationProfile = load(DIR + "medication_inhaler.tres") as MedicationProfile
	var continuous: PhysiologyComponent = _make({})
	continuous.apply_medication(medication)
	var snapshots: Array[Dictionary] = []
	var at_cough: int = -1
	var at_cooldown: int = -1
	var exhausted_at_cooldown: bool = false
	for step: int in range(TOTAL_STEPS):
		continuous.step(STEP_S, _inputs(step))
		var state: Dictionary = continuous.to_dict()
		snapshots.append(state)
		var respiratory: Dictionary = state["respiratory"]
		var stamina: Dictionary = state["stamina"]
		if at_cough < 0 and float(respiratory["pending_cough_in"]) >= 0.0:
			at_cough = step
		if at_cooldown < 0 and float(respiratory["cough_cooldown_remaining"]) > 0.0:
			at_cooldown = step
			exhausted_at_cooldown = bool(stamina["exhausted"])
	assert_true(at_cough >= 0, "a execução contínua tem uma tosse agendada (ponto a)")
	note("pontos: tosse agendada no quadro %d; cooldown de tosse no quadro %d, com stamina esgotada=%s" % [
		at_cough, at_cooldown, str(exhausted_at_cooldown)])
	for point: int in [at_cough]:
		if point < 0:
			continue
		var restored: PhysiologyComponent = _make(snapshots[point])
		var wrong: PackedStringArray = _field_mismatches(snapshots[point], restored.to_dict())
		assert_eq(wrong.size(), 0, "campo a campo no quadro %d: %s" % [point, ", ".join(wrong)])
		var first_diff: int = -1
		for offset: int in range(1, CONTINUE_STEPS + 1):
			var step: int = point + offset
			if step >= TOTAL_STEPS:
				break
			restored.step(STEP_S, _inputs(step))
			if restored.to_dict() != snapshots[step] and first_diff < 0:
				first_diff = step
		assert_eq(first_diff, -1, "a continuação a partir do quadro %d é igual à contínua" % point)
