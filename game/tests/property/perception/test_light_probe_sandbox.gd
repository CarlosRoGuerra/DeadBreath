extends TestCase
## LightExposureProbe na sandbox real: sala iluminada acima do ponto escuro. Origem: F3-005
## (integration/perception/test_light_exposure_probe.gd). Movido para a etapa de propriedades pelo Director na F5
## (TEST-006: carrega a sandbox inteira, um dos testes mais caros da suíte padrão).

const SETTLE_FRAMES: int = 3
const TOL: float = 0.000001
const SANDBOX_SCENE_PATH: String = "res://content/levels/sandbox.tscn"


func _probe(world: Node3D, pos: Vector3) -> LightExposureProbe:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	world.add_child(holder)
	var probe: LightExposureProbe = LightExposureProbe.new()
	probe.update_hz = 60.0  ## uma amostra por tick: o teste não espera o período de 10 Hz
	holder.add_child(probe)
	return probe


func test_sandbox_sala_iluminada_acima_do_ponto_escuro() -> void:
	var world: Node3D = add_isolated_world()
	var scene: PackedScene = load(SANDBOX_SCENE_PATH) as PackedScene
	assert_not_null(scene, "a sandbox carrega")
	if scene == null:
		return
	world.add_child(scene.instantiate())
	var lit: LightExposureProbe = _probe(world, Vector3(1.5, 1.2, -4.5))
	var dark: LightExposureProbe = _probe(world, Vector3(-6.0, 1.2, 6.0))
	await wait_physics_frames(SETTLE_FRAMES)
	assert_true(lit.get_exposure() > 0.3, "sob a lâmpada da sala: iluminado (%.3f)" % lit.get_exposure())
	assert_almost_eq(dark.get_exposure(), 0.0, TOL, "fora do alcance de todas as lâmpadas: escuro")
	assert_true(lit.get_exposure() > dark.get_exposure(), "sala iluminada acima do ponto escuro")
