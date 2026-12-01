extends TestCase
## F4-011 (QA Engineer): contratos numéricos da Fase 4 em funções puras, sem cena, para a suíte padrão (milissegundos).
## Fronteiras que a revisão F4-010 não exercitou: exposição 0,15 no monitor e o limiar de confirmação a 8 m em pé (0,47 e
## 0,49), a postura no limite (agachado 0,45 confirma; rastejando 0,2625 não), o teto da suspeita por audição, as constantes
## de tempo do cérebro (DATA §3.3, D4-09) e a legenda de cada fala do Observer (D4-06).

const OBSERVER_PROFILE_PATH: String = "res://content/data/ai/observer.tres"
const SUBTITLES_PATH: String = "res://content/data/subtitles/subtitles_pt_br.json"
const DIST_8_M: float = 8.0


func test_f4011_exposicao_015_a_8_m_da_visao_0_176_e_nao_confirma() -> void:
	var light: float = VisionSensor.light_factor(0.15, DIST_8_M)
	assert_almost_eq(light, 0.235, 0.0001, "exposição 0,15: luz 0,1 + 0,9 · 0,15 = 0,235 (DATA §3.2)")
	var vis: float = VisionSensor.visibility_of(1.0, VisionSensor.distance_factor(DIST_8_M, 16.0), light, 1.0, 0.0)
	assert_almost_eq(vis, 0.176, 0.001, "visibilidade a 8 m, em pé, exposição 0,15: 0,176")
	assert_true(vis < 0.4, "0,176 < min_visibility_for_confirm 0,4: não confirma")


func test_f4011_limiar_de_confirmacao_a_8_m_em_pe_entre_047_e_049() -> void:
	var limit: float = (0.4 / 0.75 - 0.1) / 0.9
	assert_almost_eq(limit, 0.4815, 0.0005, "exposição mínima para confirmar a 8 m em pé: 0,4815")
	var at_49: float = VisionSensor.visibility_of(1.0, 0.75, VisionSensor.light_factor(0.49, DIST_8_M), 1.0, 0.0)
	var at_47: float = VisionSensor.visibility_of(1.0, 0.75, VisionSensor.light_factor(0.47, DIST_8_M), 1.0, 0.0)
	assert_true(at_49 >= 0.4, "exposição 0,49: %.4f ≥ 0,4 (confirma)" % at_49)
	assert_true(at_47 < 0.4, "exposição 0,47: %.4f < 0,4 (não confirma)" % at_47)


func test_f4011_postura_no_limite_agachado_confirma_rastejando_nao() -> void:
	var crouch: float = VisionSensor.visibility_of(1.0, 0.75, 1.0, 0.6, 0.0)
	var crawl: float = VisionSensor.visibility_of(1.0, 0.75, 1.0, 0.35, 0.0)
	assert_almost_eq(crouch, 0.45, 0.0001, "agachado, iluminado, a 8 m: 0,45 (confirma)")
	assert_almost_eq(crawl, 0.2625, 0.0001, "rastejando, iluminado, a 8 m: 0,2625 (não confirma)")
	assert_true(crouch >= 0.4 and crawl < 0.4, "o limiar 0,4 separa agachado e rastejando")


func test_f4011_monitor_seen_e_threat_seguem_din_1_5_e_teto_da_audicao() -> void:
	assert_almost_eq(PlayerThreatMonitor.seen_proximity_for(8.0), 0.5833, 0.0005, "visto a 8 m: 1 − 5/12")
	assert_almost_eq(PlayerThreatMonitor.seen_proximity_for(15.0), 0.0, 0.0001, "visto a 15 m: zero")
	assert_almost_eq(PlayerThreatMonitor.heard_factor_for(30.0), 0.5, 0.0001, "ouvido a 30 dB: 0,5")
	assert_almost_eq(PlayerThreatMonitor.threat_level_for(0.2, 0.9, false), 0.45, 0.0001, "ameaça = max(0,2; 0,5 · 0,9)")
	var profile: AIProfile = load(OBSERVER_PROFILE_PATH) as AIProfile
	assert_not_null(profile, "perfil do Observer carrega")
	if profile == null:
		return
	assert_almost_eq(EnemyBrain.hearing_suspicion_gain(30.0, 15.0, profile), 0.6, 0.0001, "30 dB com limiar 15: +0,6 (AI-02)")
	assert_almost_eq(EnemyBrain.hearing_suspicion_gain(60.0, 15.0, profile), 0.6, 0.0001, "teto de 0,6 por evento")


func test_f4011_constantes_do_cerebro_e_falas_com_legenda() -> void:
	assert_almost_eq(EnemyBrain.LOST_CONTACT_NO_SIGHT_S, 1.5, 0.0001, "CHASE → LOST_CONTACT: 1,5 s sem visão (DATA §3.3)")
	assert_almost_eq(EnemyBrain.INVESTIGATE_WATCH_S, 3.0, 0.0001, "INVESTIGATE → SEARCH: 3 s no ponto sem visão")
	assert_almost_eq(EnemyBrain.RETURN_TIMEOUT_S, 30.0, 0.0001, "RETURN com tempo limite de 30 s (D4-09)")
	assert_almost_eq(EnemyBrain.SUSPICION_RELAX_BELOW, 0.15, 0.0001, "SUSPICIOUS → PATROL abaixo de 0,15")
	var text: String = FileAccess.get_file_as_string(SUBTITLES_PATH)
	var data: Variant = JSON.parse_string(text)
	assert_true(data is Dictionary, "o arquivo de legendas é um JSON com dicionário")
	if not (data is Dictionary):
		return
	var keys: Dictionary = data as Dictionary
	for voice: String in ["voice_suspicious", "voice_investigate", "voice_chase_shout", "voice_search"]:
		var key: String = "subtitle." + voice
		assert_true(keys.has(key) and str(keys[key]).begins_with("[Observador]"), "legenda de %s existe no formato [Observador]" % voice)
