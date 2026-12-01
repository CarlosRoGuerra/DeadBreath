extends SceneTree
## F5-006 (Art & Environment): primeira referência de custo de quadro do térreo do capítulo 1, com janela (GPU).
## Ferramenta de arte, fora do jogo. Não é carregada pelo jogo. Como o arquivo fica em game/ só durante a medição:
##   copy tools\art\perf_f5006.gd game\tmp_f5006_perf.gd
##   & (Get-GodotPath) --path D:\Dev\DeadBreath\game --resolution 1920x1080 `
##       --script res://tmp_f5006_perf.gd -- --out=D:\Dev\DeadBreath\Docs\QA\EVIDENCE\F5-006_desempenho_run1.txt
##   del game\tmp_f5006_perf.gd   (e o .uid, se aparecer)
##
## Vsync desligado (DisplayServer). Seis pontos fixos (um por cômodo medido), a física do jogador congelada para a
## câmera ficar parada. Em cada ponto: 120 quadros de aquecimento e 300 quadros medidos (tempo de parede entre quadros).
## Imprime média, p95 e máximo por ponto e no total. Não é a medição completa (F7); é a primeira referência.

const LEVEL_PATH: String = "res://content/levels/ch1_terreo.tscn"
const WARMUP_FRAMES: int = 120
const MEASURE_FRAMES: int = 300
const POINTS: Array[Dictionary] = [
	{"name": "quarto", "pos": Vector3(4.2, 0.0, -8.6)},
	{"name": "sala", "pos": Vector3(3.6, 0.0, -4.4)},
	{"name": "lavanderia", "pos": Vector3(1.6, 0.0, -0.5)},
	{"name": "corredor", "pos": Vector3(7.0, 0.0, -8.5)},
	{"name": "cozinha", "pos": Vector3(10.0, 0.0, -9.0)},
	{"name": "hall", "pos": Vector3(10.0, 0.0, -1.2)},
]

var _out_dir: String = ""
var _out_file: String = ""
var _player: Node3D = null
var _started: bool = false
var _lines: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_file = arg.substr(6)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var packed: PackedScene = load(LEVEL_PATH) as PackedScene
	var level: Node3D = packed.instantiate() as Node3D
	get_root().add_child(level)
	_player = level.get_node("Player") as Node3D
	_player.set_physics_process(false)
	_log("Medicao F5-006: desempenho do termo do capitulo 1 com janela")
	_log("vsync=%d renderer=%s resolucao=%s" % [DisplayServer.window_get_vsync_mode(), str(RenderingServer.get_video_adapter_name()), str(DisplayServer.window_get_size())])
	_log("aquecimento=%d quadros medidos=%d por ponto" % [WARMUP_FRAMES, MEASURE_FRAMES])
	var all_ms: PackedFloat64Array = PackedFloat64Array()
	for point: Dictionary in POINTS:
		_player.global_position = point["pos"]
		for i: int in range(WARMUP_FRAMES):
			await process_frame
		var times: PackedFloat64Array = PackedFloat64Array()
		var last: int = Time.get_ticks_usec()
		for i: int in range(MEASURE_FRAMES):
			await process_frame
			var now: int = Time.get_ticks_usec()
			times.append(float(now - last) / 1000.0)
			last = now
		all_ms.append_array(times)
		_log_stats(String(point["name"]), times)
	_log_stats("TOTAL", all_ms)
	_write()
	quit(0)


func _log_stats(label: String, times: PackedFloat64Array) -> void:
	var sorted: Array = Array(times)
	sorted.sort()
	var total: float = 0.0
	for t: float in sorted:
		total += t
	var mean: float = total / float(sorted.size())
	var p95: float = sorted[int(floor(0.95 * float(sorted.size() - 1)))]
	var worst: float = sorted[sorted.size() - 1]
	_log("%s: media=%.3f ms p95=%.3f ms max=%.3f ms n=%d fps_medio=%.1f" % [label, mean, p95, worst, sorted.size(), 1000.0 / mean])


func _log(text: String) -> void:
	print(text)
	_lines.append(text)


func _write() -> void:
	if _out_file == "":
		return
	var handle: FileAccess = FileAccess.open(_out_file, FileAccess.WRITE)
	if handle == null:
		push_error("nao foi possivel gravar " + _out_file)
		return
	handle.store_string("\n".join(_lines) + "\n")
	handle.close()
