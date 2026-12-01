#!/usr/bin/env python3
"""Gera game/content/levels/ch1_terreo.tscn (F5-001, Level Designer): térreo parcial da casa dos Teixeira (capítulo 1).

Ferramenta de level design, fora do jogo. A cena é texto (.tscn format=3); este script só escreve a planta. Para mudar
o nível, edite as constantes abaixo e rode de novo:

    python tools/level/gen_ch1_terreo.py     (cria o .tres vazio se faltar e escreve a cena)
    bake_ch1_navmesh.gd                      (assa a malha; instruções no cabeçalho do próprio arquivo)

Convenções (iguais às da sandbox, tools/level/gen_sandbox.py):
- 1 unidade = 1 m; y = 0 é o topo do piso; paredes com 3,0 m de altura e 0,2 m de espessura; teto em 3,05 m.
- Planta: x de 0 a 14 (leste), z de -12 a 0 (norte a sul). A entrada da casa fica na parede sul (z = 0).
- Colisores de piso (StaticBody3D) levam o metadado `surface` (StringName) lido pelo PlayerMotor.
- Portas: marcadores do grupo door_slot (LevelSlots cria a Door com nome = door_id). O painel tem 0,9 m; a
  dobradiça fica na borda -Z do vão (LevelSlots, F1-009), a 0,45 m do centro do vão.
- Pickups: marcadores do grupo pickup_slot com persist_id único (ARC-02). Esconderijos: hideable_slot (hide_type,
  persist_id, approach). Pistas: clue_point. Gatilhos de objetivo: objective_trigger. Queda: fall_point.
- Navegação: NavigationRegion3D (malha em ch1_terreo_navmesh.tres, assada por bake_ch1_navmesh.gd), um
  NavigationLink3D por porta interna (NavLink_<door_id>, bidirecional, meta door_id). A porta de entrada não tem link:
  o inimigo não sai da casa. Rota do Observer: grupo patrol_point, metas route_id e order. Surgimento: enemy_slot.
- Acústica: RoomVolume (uma por cômodo, quintal incluído) e Portal (um por porta).
- Esta cena não põe o Observer: o Director monta a cena jogável com o inimigo (como na sandbox_ia).
"""

import math
import os
import sys

ROOT: str = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_PATH: str = os.path.join(ROOT, "game", "content", "levels", "ch1_terreo.tscn")
NAVMESH_PATH: str = os.path.join(ROOT, "game", "content", "levels", "ch1_terreo_navmesh.tres")
NAVMESH_RES: str = "res://content/levels/ch1_terreo_navmesh.tres"

WALL_T: float = 0.2
WALL_H: float = 3.0
DOOR_W: float = 0.9
DOOR_H: float = 2.0
DOOR_SLOT_H: float = 1.0          # LevelSlots põe o slot 1,0 m acima do piso
HINGE_INSET: float = DOOR_W / 2   # dobradiça: borda -Z do vão, a 0,45 m do centro
CEIL_Y: float = 3.05
CEIL_T: float = 0.1
GRAVITY: float = 9.81
MIN_PATROL_HINGE_M: float = 1.2   # lição GAME-019 / BUG-017: nenhum ponto de patrulha a menos disso de uma dobradiça
FOG_DENSITY: float = 0.03
FOG_ALBEDO: tuple[float, float, float] = (0.55, 0.57, 0.62)
AMBIENT_ENERGY: float = 0.12

MAT_PATHS: dict[str, str] = {
	"wood": "res://content/materials/mat_floor_wood.tres",
	"carpet": "res://content/materials/mat_floor_carpet.tres",
	"tile": "res://content/materials/mat_floor_tile.tres",
	"concrete": "res://content/materials/mat_floor_concrete.tres",
	"plaster": "res://content/materials/mat_wall_plaster.tres",
	# F5-006: materiais procedurais (sem textura) para móveis, eletrodomésticos e detalhes.
	"furniture": "res://content/materials/mat_furniture_wood.tres",
	"enamel": "res://content/materials/mat_appliance_enamel.tres",
	"counter": "res://content/materials/mat_counter_stone.tres",
	"plastic": "res://content/materials/mat_plastic_dark.tres",
	"bedding": "res://content/materials/mat_bedding_cloth.tres",
	"paper": "res://content/materials/mat_paper_photo.tres",
	"book_muted": "res://content/materials/mat_book_muted.tres",
	"book_slate": "res://content/materials/mat_book_slate.tres",
	"chrome": "res://content/materials/mat_chrome_worn.tres",
	"lamp_shade": "res://content/materials/mat_lamp_shade.tres",
	"lamp_bulb": "res://content/materials/mat_lamp_bulb.tres",
}
PROP_RES_DIR: str = "res://content/props/ch1/"
CEILING_BOTTOM_Y: float = 3.0   # teto: caixa de 3,05 com 0,1 de espessura; a face de baixo fica em 3,0

# Cômodos: id -> (x0, x1, z0, z1, superfície do piso). Eixos de parede.
ROOMS: dict[str, tuple[float, float, float, float, str]] = {
	"quarto": (0.0, 6.0, -12.0, -7.0, "carpet"),
	"sala": (0.0, 6.0, -7.0, -3.0, "wood"),
	"lavanderia": (0.0, 6.0, -3.0, 0.0, "concrete"),
	"corredor": (6.0, 8.0, -12.0, -3.0, "wood"),
	"cozinha": (8.0, 14.0, -12.0, -7.0, "tile"),
	"banheiro": (8.0, 11.0, -7.0, -3.0, "tile"),
	"despensa": (11.0, 14.0, -7.0, -3.0, "concrete"),
	"hall": (6.0, 14.0, -3.0, 0.0, "tile"),
}
QUINTAL: tuple[float, float, float, float, str] = (6.0, 14.0, 0.0, 3.0, "concrete")  # exterior, sem teto, fora da malha
NO_CEILING: set[str] = {"quintal"}

# Acústica por cômodo (DATA 2.3, madrugada com chuva). Quintal: exterior, sem reverb (38 dB).
ROOM_ACOUSTICS: dict[str, tuple[float, str]] = {
	"quarto": (22.0, "reverb_small"),
	"sala": (28.0, "reverb_small"),
	"lavanderia": (24.0, "reverb_small"),
	"corredor": (22.0, "reverb_large"),
	"cozinha": (22.0, "reverb_small"),
	"banheiro": (22.0, "reverb_small"),
	"despensa": (22.0, "reverb_small"),
	"hall": (22.0, "reverb_large"),
	"quintal": (38.0, ""),
}

# Portas. axis "x": parede em x = fixed, o centro varia em z. axis "z": o contrário.
# nav: False só na porta de entrada (o inimigo não sai da casa; sem NavigationLink3D).
OPENINGS: list[dict[str, object]] = [
	{"door_id": "door_qh_corredor", "axis": "x", "fixed": 6.0, "center": -9.5, "state": "closed", "room_a": "quarto", "room_b": "corredor", "nav": True},
	{"door_id": "door_corr_cozinha", "axis": "x", "fixed": 8.0, "center": -9.5, "state": "closed", "room_a": "corredor", "room_b": "cozinha", "nav": True},
	{"door_id": "door_corr_sala", "axis": "x", "fixed": 6.0, "center": -5.0, "state": "closed", "room_a": "corredor", "room_b": "sala", "nav": True},
	{"door_id": "door_lav_hall", "axis": "x", "fixed": 6.0, "center": -1.5, "state": "closed", "room_a": "lavanderia", "room_b": "hall", "nav": True},
	{"door_id": "door_sala_lav", "axis": "z", "fixed": -3.0, "center": 0.8, "state": "closed", "room_a": "sala", "room_b": "lavanderia", "nav": True},
	{"door_id": "door_corr_hall", "axis": "z", "fixed": -3.0, "center": 7.0, "state": "closed", "room_a": "corredor", "room_b": "hall", "nav": True},
	{"door_id": "door_hall_banheiro", "axis": "z", "fixed": -3.0, "center": 9.5, "state": "closed", "room_a": "hall", "room_b": "banheiro", "nav": True},
	{"door_id": "door_coz_despensa", "axis": "z", "fixed": -7.0, "center": 12.5, "state": "closed", "room_a": "cozinha", "room_b": "despensa", "nav": True},
	{"door_id": "door_entrada", "axis": "z", "fixed": 0.0, "center": 8.5, "state": "locked", "room_a": "hall", "room_b": "quintal", "nav": False},
]
OPENING_CENTER: dict[str, float] = {str(o["door_id"]): float(o["center"]) for o in OPENINGS}  # type: ignore[arg-type]

# Paredes: (eixo, valor fixo, início, fim, door_id ou None). Eixo "x": x = fixo, z de início a fim. "z": o contrário.
WALLS: list[tuple[str, float, float, float, str | None]] = [
	("z", -12.0, 0.0, 14.0, None),              # norte (exterior)
	("z", 0.0, 0.0, 6.0, "window"),          # sul, lavanderia (exterior): janela para a luz de lua
	("z", 0.0, 6.0, 14.0, "door_entrada"),      # sul, hall: entrada
	("x", 0.0, -12.0, 0.0, None),               # oeste (exterior)
	("x", 14.0, -12.0, 0.0, None),              # leste (exterior)
	("x", 6.0, -12.0, -7.0, "door_qh_corredor"),
	("x", 6.0, -7.0, -3.0, "door_corr_sala"),
	("x", 6.0, -3.0, 0.0, "door_lav_hall"),
	("x", 8.0, -12.0, -7.0, "door_corr_cozinha"),
	("x", 8.0, -7.0, -3.0, None),               # corredor | banheiro (sem porta: banheiro só pelo hall)
	("z", -7.0, 0.0, 6.0, None),                # quarto | sala
	("z", -7.0, 8.0, 11.0, None),               # cozinha | banheiro
	("z", -7.0, 11.0, 14.0, "door_coz_despensa"),
	("x", 11.0, -7.0, -3.0, None),            # banheiro | despensa (sem porta: a despensa só pela cozinha)
	("z", -3.0, 0.0, 6.0, "door_sala_lav"),     # sala | lavanderia
	("z", -3.0, 6.0, 8.0, "door_corr_hall"),    # corredor | hall
	("z", -3.0, 8.0, 11.0, "door_hall_banheiro"),
	("z", -3.0, 11.0, 14.0, None),              # despensa | hall
]

# Mobília e volumes sólidos (greybox): (nome, centro, tamanho, material, surface ou None). Entram na malha.
FURNITURE: list[tuple[str, tuple[float, float, float], tuple[float, float, float], str, str | None]] = [
	# Quarto de hóspedes: criado-mudo. A cama, o guarda-roupa e a estante são os esconderijos (HIDEABLES): a cena do
	# esconderijo traz o próprio volume de colisão (F5-006/F5-007a: o greybox sólido deles saiu; a malha é reassada).
	("Criado_mudo", (3.0, 0.3, -11.1), (0.6, 0.6, 0.6), "furniture", None),
	# Sala: plataforma de 0,54 m (queda) com três degraus de 0,18 m no lado leste; estante a 0,8 m da parede norte;
	# aparador com a secretária eletrônica (CLUE-C1-03).
	("Plataforma_sala", (0.75, 0.27, -5.4), (1.5, 0.54, 2.8), "wood", "wood"),
	("Degrau_sala_1", (2.5, 0.09, -5.4), (0.4, 0.18, 2.8), "wood", "wood"),
	("Degrau_sala_2", (2.1, 0.18, -5.4), (0.4, 0.36, 2.8), "wood", "wood"),
	("Degrau_sala_3", (1.7, 0.27, -5.4), (0.4, 0.54, 2.8), "wood", "wood"),
	("Aparador_sala", (5.25, 0.4, -3.65), (1.3, 0.8, 0.7), "furniture", None),
	# Cozinha: bancada e geladeira (CLUE-C1-02 na porta da geladeira).
	("Bancada_cozinha", (10.0, 0.45, -11.5), (1.6, 0.9, 0.6), "counter", None),
	("Geladeira", (13.3, 0.9, -11.4), (1.0, 1.8, 0.8), "enamel", None),
	# Banheiro: pia. Lavanderia: máquina de lavar.
	("Pia_banheiro", (10.35, 0.45, -6.3), (1.1, 0.9, 0.6), "enamel", None),
	("Maquina_lavar", (0.7, 0.45, -1.2), (0.8, 0.9, 0.8), "enamel", None),
]

# Esconderijos (3 do slice). position = centro do volume de ocultação; approach = ponto caminhável de onde se entra.
# position = origem do nó do esconderijo (a frente, onde o jogador entra; é também o ponto de inspeção da IA).
# rot_y = rotação em graus. Volumes: guarda-roupa, de z -11,32 a -10,4 (fundo na parede norte, a 0,6 m dela);
# debaixo da cama, de z -8,6 a -10,6 (o vão sob o estrado); atrás da estante, girada 90°: o vão de 0,8 m entre a
# estante (z -5,78 a -6,18) e a parede norte da sala (z -7,0). Ver LEVEL_DESIGN §6.
HIDEABLES: list[dict[str, object]] = [
	{"persist_id": "hide_guarda_roupa_quarto", "hide_type": "wardrobe", "room": "quarto",
	 "position": (4.5, 0.0, -10.4), "rot_y": 0.0, "approach": (4.5, 0.0, -10.4)},
	{"persist_id": "hide_debaixo_cama_quarto", "hide_type": "under_bed", "room": "quarto",
	 "position": (1.4, 0.0, -8.6), "rot_y": 0.0, "approach": (1.4, 0.0, -8.6)},
	{"persist_id": "hide_atras_estante_sala", "hide_type": "behind_furniture", "room": "sala",
	 "position": (4.4, 0.0, -5.38), "rot_y": 90.0, "approach": (4.4, 0.0, -5.38)},
]

# Recursos (Pickup, persist_id único). approach: ponto caminhável para o teste de alcance, quando o item está sobre móvel.
PICKUPS: list[dict[str, object]] = [
	# Duas fontes da chave da porta da frente (D5-06): cozinha (beco com luz, perto da ronda) e lavanderia (escura, rota B).
	{"node": "PickupSlot_chave_cozinha", "persist_id": "pickup_chave_cozinha", "item_id": "house_key", "room": "cozinha",
	 "position": (9.5, 0.92, -11.5), "approach": (9.5, 0.0, -10.2)},
	{"node": "PickupSlot_chave_lavanderia", "persist_id": "pickup_chave_lavanderia", "item_id": "house_key", "room": "lavanderia",
	 "position": (1.6, 0.05, -2.6), "approach": None},
	{"node": "PickupSlot_bombinha_cozinha", "persist_id": "pickup_bombinha_cozinha", "item_id": "inhaler", "room": "cozinha",
	 "position": (10.0, 0.92, -11.5), "approach": (10.0, 0.0, -10.2)},
	{"node": "PickupSlot_bombinha_lavanderia", "persist_id": "pickup_bombinha_lavanderia", "item_id": "inhaler", "room": "lavanderia",
	 "position": (4.6, 0.05, -2.2), "approach": None},
	{"node": "PickupSlot_agua_banheiro", "persist_id": "pickup_agua_banheiro", "item_id": "water", "room": "banheiro",
	 "position": (10.35, 0.92, -6.3), "approach": (10.35, 0.0, -5.0)},
	{"node": "PickupSlot_distracao_sala", "persist_id": "pickup_distracao_sala", "item_id": "distraction_can", "room": "sala",
	 "position": (4.2, 0.05, -4.6), "approach": None},
	{"node": "PickupSlot_distracao_hall", "persist_id": "pickup_distracao_hall", "item_id": "distraction_can", "room": "hall",
	 "position": (12.5, 0.05, -1.4), "approach": None},
]

# Pistas (clue_point). position: onde a pista está (ou de onde se ouve). approach: ponto caminhável para o teste.
CLUES: list[dict[str, object]] = [
	# subtitle_key: chave da tabela de legendas (subtitles_pt_br.json, F5-007b). voice_id: som da voz provisória (F5-007b);
	# vazio = só legenda. overheard: área (o jogador ouve ao entrar); photo e recording: interativos (E).
	{"clue_id": "CLUE-C1-01", "kind": "overheard", "room": "sala", "position": (3.6, 0.0, -4.4), "approach": None,
	 "subtitle_key": "clue.c1_01", "voice_id": "voice_clue_c1_01_intruders"},
	{"clue_id": "CLUE-C1-02", "kind": "photo", "room": "cozinha", "position": (12.4, 1.2, -11.4), "approach": (12.4, 0.0, -11.4),
	 "subtitle_key": "clue.c1_02", "voice_id": ""},
	{"clue_id": "CLUE-C1-03", "kind": "recording", "room": "sala", "position": (5.25, 0.85, -3.65), "approach": (5.25, 0.0, -4.4),
	 "subtitle_key": "clue.c1_03", "voice_id": "voice_clue_c1_03_bianca"},
	{"clue_id": "CLUE-C1-04", "kind": "overheard", "room": "corredor", "position": (7.0, 0.0, -8.5), "approach": None,
	 "subtitle_key": "clue.c1_04", "voice_id": "voice_clue_c1_04_rocha"},
]

# Gatilhos de objetivo (objective_trigger), com os IDs e eventos de content/data/objectives/ch1/ (F5-004).
# Só marcam: a lógica é da F5-004. D5-06: ch1_find_key conclui com QUALQUER um dos dois eventos de chave (OR) e abre a
# porta da frente (unlocks). ch1_exit_house exige ch1_find_key e conclui com um dos dois eventos de saída, conforme a
# rota (route_pass: marcador que só a rota indicada atravessa). ch1_listen_message é secundário e não bloqueia nada.
OBJECTIVE_TRIGGERS: list[dict[str, object]] = [
	{"objective_id": "ch1_listen_message", "trigger": "clue_read", "target": "CLUE-C1-03", "event": "ch1_clue_c1_03_heard",
	 "kind": "secondary", "room": "sala", "position": (5.25, 0.85, -3.65)},
	{"objective_id": "ch1_find_key", "trigger": "pickup", "target": "pickup_chave_cozinha", "event": "ch1_key_found_kitchen",
	 "room": "cozinha", "position": (9.5, 0.92, -11.5)},
	{"objective_id": "ch1_find_key", "trigger": "pickup", "target": "pickup_chave_lavanderia", "event": "ch1_key_found_service",
	 "room": "lavanderia", "position": (1.6, 0.05, -2.6)},
	{"objective_id": "ch1_find_key", "trigger": "event_or", "events": "ch1_key_found_kitchen,ch1_key_found_service",
	 "unlocks": "door_entrada", "room": "hall", "position": (8.5, 0.0, -1.0)},
	{"objective_id": "ch1_exit_house", "trigger": "route_pass", "route": "short", "target": "door_corr_hall",
	 "room": "corredor", "position": (7.0, 0.0, -3.8)},
	{"objective_id": "ch1_exit_house", "trigger": "route_pass", "route": "long", "target": "door_lav_hall",
	 "room": "lavanderia", "position": (3.0, 0.0, -1.5)},
	{"objective_id": "ch1_exit_house", "trigger": "exit_zone", "requires": "ch1_find_key",
	 "event_short": "ch1_exit_reached_short_route", "event_long": "ch1_exit_reached_long_route",
	 "room": "quintal", "position": (8.5, 0.0, 1.5)},
]
EXIT_RADIUS_M: float = 1.2

# Queda alcançável (GAME-011): borda sul da plataforma, a 0,54 m do piso da sala.
FALL_POINTS: list[dict[str, object]] = [
	{"fall_id": "queda_plataforma_sala", "room": "sala", "position": (0.75, 0.54, -4.2), "height_m": 0.54},
]

# Rota do Observer (laço: o último ponto volta ao primeiro). Ordem e cômodo em comentário.
# Nunca cruza door_qh_corredor (trancada no início: a rota só entra no quarto depois do objetivo; não passa por ela).
OBSERVER_ROUTE_ID: str = "observer"
OBSERVER_ROUTE: list[tuple[str, tuple[float, float, float]]] = [
	("hall", (11.0, 0.0, -1.2)),
	("corredor", (7.3, 0.0, -4.4)),
	("sala", (3.6, 0.0, -5.0)),
	("lavanderia", (2.0, 0.0, -1.5)),
	("hall", (9.5, 0.0, -1.5)),
	("cozinha", (11.0, 0.0, -9.0)),
	("corredor", (7.0, 0.0, -11.0)),
]
OBSERVER_SPAWN: tuple[float, float, float] = (12.5, 0.0, -5.0)   # despensa (atrás de door_coz_despensa)
OBSERVER_ID: str = "observer"
OBSERVER_PROFILE: str = "observer"
PLAYER_SPAWN: tuple[float, float, float] = (4.2, 0.0, -8.6)

# Luzes (ART_DIRECTION §3): uma principal com sombra por cômodo; acentos sem sombra. (nome, cômodo, posição, cor,
# energia, alcance em m, sombra). Energias iniciais: calibradas pela captura com janela (ver LEVEL_DESIGN §5).
LIGHTS: list[tuple[str, str, tuple[float, float, float], tuple[float, float, float], float, float, bool]] = [
	("Lamp_quarto", "quarto", (3.0, 2.6, -9.5), (0.91, 0.72, 0.48), 0.45, 6.0, True),
	("Lamp_sala", "sala", (3.0, 2.6, -5.0), (0.91, 0.72, 0.48), 0.36, 7.0, True),
	("Lamp_corredor", "corredor", (7.0, 2.5, -7.5), (0.91, 0.72, 0.48), 0.6, 6.0, True),
	("Lamp_cozinha", "cozinha", (11.0, 2.6, -9.5), (0.91, 0.72, 0.48), 0.34, 6.0, True),
	("Lamp_hall", "hall", (9.5, 2.6, -1.5), (0.91, 0.72, 0.48), 0.2, 7.0, True),
	("Lamp_lavanderia", "lavanderia", (3.0, 2.4, -1.5), (0.50, 0.58, 0.66), 0.18, 4.0, True),
	("Accent_banheiro", "banheiro", (9.5, 2.4, -5.0), (0.50, 0.58, 0.66), 0.12, 3.0, False),
	("Accent_despensa", "despensa", (12.5, 2.4, -5.0), (0.50, 0.58, 0.66), 0.05, 3.0, False),
	("Accent_quintal", "quintal", (10.0, 2.6, 1.5), (0.50, 0.58, 0.66), 0.1, 6.0, False),
]


def f(value: float) -> str:
	text: str = ("%.4f" % value).rstrip("0").rstrip(".")
	if text in ("", "-0"):
		return "0"
	return text


def vec(x: float, y: float, z: float) -> str:
	return "Vector3(%s, %s, %s)" % (f(x), f(y), f(z))


def color(rgb: tuple[float, float, float]) -> str:
	return "Color(%s, %s, %s, 1)" % (f(rgb[0]), f(rgb[1]), f(rgb[2]))


def sname(text: str) -> str:
	return "&\"%s\"" % text


def meta_value(value: object) -> str:
	if isinstance(value, bool):
		return "true" if value else "false"
	if isinstance(value, int):
		return str(value)
	if isinstance(value, float):
		return f(value)
	if isinstance(value, str):
		return sname(value)
	if isinstance(value, tuple):
		return vec(float(value[0]), float(value[1]), float(value[2]))  # type: ignore[index]
	raise ValueError("valor de metadado sem formato: %r" % (value,))


class Scene:
	def __init__(self) -> None:
		self.ext: list[tuple[str, str, str]] = []
		self.subs: list[str] = []
		self.nodes: list[str] = []
		self._ids: int = 0
		self._node_paths: set[str] = set()

	def _new_id(self, prefix: str) -> str:
		self._ids += 1
		return "%s_%d" % (prefix, self._ids)

	def ext_res(self, res_type: str, path: str) -> str:
		for kind, existing_path, existing_id in self.ext:
			if existing_path == path and kind == res_type:
				return existing_id
		res_id: str = self._new_id("ext")
		self.ext.append((res_type, path, res_id))
		return res_id

	def sub_res(self, res_type: str, props: list[str]) -> str:
		res_id: str = self._new_id(res_type)
		lines: list[str] = ["[sub_resource type=\"%s\" id=\"%s\"]" % (res_type, res_id)]
		lines.extend(props)
		self.subs.append("\n".join(lines))
		return res_id

	def node(self, name: str, node_type: str, parent: str, props: list[str] | None = None,
			groups: list[str] | None = None, instance_ext: str | None = None) -> str:
		"""parent é o caminho relativo à raiz; '' = filho direto da raiz ("Ch1Terreo").
		Devolve o caminho relativo do próprio nó, para servir de parent dos filhos."""
		full: str = (parent + "/" + name) if parent else name
		if full in self._node_paths:
			raise ValueError("nó duplicado: " + full)
		self._node_paths.add(full)
		if not self.nodes:
			# primeiro nó = raiz da cena (sem atributo parent)
			header: str = "[node name=\"%s\" type=\"%s\"]" % (name, node_type)
		else:
			parent_attr: str = "." if parent == "" else parent
			if instance_ext is not None:
				header = "[node name=\"%s\" parent=\"%s\" instance=ExtResource(\"%s\")]" % (name, parent_attr, instance_ext)
			else:
				header = "[node name=\"%s\" type=\"%s\" parent=\"%s\"" % (name, node_type, parent_attr)
				if groups:
					header += " groups=[%s]" % ", ".join("\"%s\"" % g for g in groups)
				header += "]"
		lines: list[str] = [header]
		lines.extend(props or [])
		self.nodes.append("\n".join(lines))
		return full

	def text(self) -> str:
		load_steps: int = len(self.ext) + len(self.subs) + 1
		parts: list[str] = ["[gd_scene load_steps=%d format=3]" % load_steps, ""]
		for kind, path, res_id in self.ext:
			parts.append("[ext_resource type=\"%s\" path=\"%s\" id=\"%s\"]" % (kind, path, res_id))
		parts.append("")
		for sub in self.subs:
			parts.append(sub)
			parts.append("")
		for node_text in self.nodes:
			parts.append(node_text)
			parts.append("")
		return "\n".join(parts).rstrip("\n") + "\n"


def static_box(scene: Scene, parent: str, name: str, center: tuple[float, float, float], size: tuple[float, float, float],
		mat_key: str | None, surface: str | None = None) -> None:
	"""StaticBody3D na camada 1 com colisor de caixa e malha de caixa. surface vai para o metadado do corpo."""
	props: list[str] = ["position = %s" % vec(*center)]
	if surface is not None:
		props.append("metadata/surface = %s" % sname(surface))
	body: str = scene.node(name, "StaticBody3D", parent, props)
	shape_id: str = scene.sub_res("BoxShape3D", ["size = %s" % vec(*size)])
	scene.node("Collision", "CollisionShape3D", body, ["shape = SubResource(\"%s\")" % shape_id])
	mesh_id: str = scene.sub_res("BoxMesh", ["size = %s" % vec(*size)])
	mesh_props: list[str] = ["mesh = SubResource(\"%s\")" % mesh_id]
	if mat_key is not None:
		mat_id: str = scene.ext_res("Material", MAT_PATHS[mat_key])
		mesh_props.append("material_override = ExtResource(\"%s\")" % mat_id)
	scene.node("Mesh", "MeshInstance3D", body, mesh_props)


def opening(door_id: str) -> dict[str, object]:
	for item in OPENINGS:
		if str(item["door_id"]) == door_id:
			return item
	raise ValueError("porta desconhecida: " + door_id)


def wall(scene: Scene, parent: str, name: str, axis: str, fixed: float, a: float, b: float, door_id: str | None) -> None:
	"""Parede de a até b. Com door_id, abre o vão de DOOR_W e põe a verga até o topo. Pontas com meia espessura a mais."""
	start: float = a - WALL_T / 2
	end: float = b + WALL_T / 2
	segments: list[tuple[float, float]] = [(start, end)]
	if door_id is not None:
		center: float = OPENING_CENTER[door_id]
		segments = [(start, center - DOOR_W / 2), (center + DOOR_W / 2, end)]
	for index, (s, e) in enumerate(segments):
		if axis == "x":
			static_box(scene, parent, "%s_%d" % (name, index), (fixed, WALL_H / 2, (s + e) / 2), (WALL_T, WALL_H, e - s), "plaster")
		else:
			static_box(scene, parent, "%s_%d" % (name, index), ((s + e) / 2, WALL_H / 2, fixed), (e - s, WALL_H, WALL_T), "plaster")
	if door_id is not None:
		center = OPENING_CENTER[door_id]
		lintel_y: float = (DOOR_H + WALL_H) / 2
		lintel_h: float = WALL_H - DOOR_H
		if axis == "x":
			static_box(scene, parent, name + "_verga", (fixed, lintel_y, center), (WALL_T, lintel_h, DOOR_W), "plaster")
		else:
			static_box(scene, parent, name + "_verga", (center, lintel_y, fixed), (DOOR_W, lintel_h, WALL_T), "plaster")


# Janela da lavanderia (parede sul, z = 0): x de 2,0 a 3,5; peitoril a 1,1 m; verga a 2,1 m. Vidro não modelado.
WINDOW: tuple[float, float, float, float] = (2.0, 3.5, 1.1, 2.1)


def window_wall(scene: Scene, parent: str, name: str, z: float, a: float, b: float,
		window: tuple[float, float, float, float]) -> None:
	"""Parede em z = const, de a até b, com uma janela (x0, x1, peitoril, verga). Cheia à esquerda, à direita, sob e sobre."""
	x0, x1, sill, top = window
	left_s: float = a - WALL_T / 2
	right_e: float = b + WALL_T / 2
	static_box(scene, parent, name + "_esq", ((left_s + x0) / 2, WALL_H / 2, z), (x0 - left_s, WALL_H, WALL_T), "plaster")
	static_box(scene, parent, name + "_dir", ((x1 + right_e) / 2, WALL_H / 2, z), (right_e - x1, WALL_H, WALL_T), "plaster")
	static_box(scene, parent, name + "_peitoril", ((x0 + x1) / 2, sill / 2, z), (x1 - x0, sill, WALL_T), "plaster")
	static_box(scene, parent, name + "_verga", ((x0 + x1) / 2, (top + WALL_H) / 2, z), (x1 - x0, WALL_H - top, WALL_T), "plaster")


def build_geometry(scene: Scene) -> None:
	scene.node("Geometry", "Node3D", "")
	scene.node("Floors", "Node3D", "Geometry")
	for room_id, (x0, x1, z0, z1, surface) in ROOMS.items():
		static_box(scene, "Geometry/Floors", "Floor_" + room_id, ((x0 + x1) / 2, -0.5, (z0 + z1) / 2),
			(x1 - x0, 1.0, z1 - z0), surface, surface)
	scene.node("Yard", "Node3D", "Geometry")
	qx0, qx1, qz0, qz1, qsurface = QUINTAL
	static_box(scene, "Geometry/Yard", "Floor_quintal", ((qx0 + qx1) / 2, -0.5, (qz0 + qz1) / 2),
		(qx1 - qx0, 1.0, qz1 - qz0), qsurface, qsurface)

	scene.node("Walls", "Node3D", "Geometry")
	for index, (axis, fixed, a, b, door_id) in enumerate(WALLS):
		if door_id == "window":
			window_wall(scene, "Geometry/Walls", "Wall_%02d" % index, fixed, a, b, WINDOW)
			continue
		wall(scene, "Geometry/Walls", "Wall_%02d" % index, axis, fixed, a, b, door_id)

	scene.node("Ceilings", "Node3D", "Geometry")
	for room_id, (x0, x1, z0, z1, _surface) in ROOMS.items():
		if room_id in NO_CEILING:
			continue
		static_box(scene, "Geometry/Ceilings", "Ceil_" + room_id, ((x0 + x1) / 2, CEIL_Y, (z0 + z1) / 2),
			(x1 - x0, CEIL_T, z1 - z0), "plaster")

	scene.node("Furniture", "Node3D", "Geometry")
	for name, center, size, mat, surface in FURNITURE:
		static_box(scene, "Geometry/Furniture", name, center, size, mat, surface)


def build_lights(scene: Scene) -> None:
	scene.node("Lights", "Node3D", "")
	scene.node("Lua_janela_lavanderia", "SpotLight3D", "Lights", [
		"transform = %s" % moon_transform(),
		"light_color = %s" % color(MOON_COLOR),
		"light_energy = %s" % f(MOON_ENERGY),
		"spot_range = %s" % f(MOON_RANGE_M),
		"spot_angle = %s" % f(MOON_ANGLE_DEG),
		"shadow_enabled = true",
	])
	for name, _room, pos, rgb, energy, rng, shadow in LIGHTS:
		props: list[str] = [
			"position = %s" % vec(*pos),
			"light_color = %s" % color(rgb),
			"light_energy = %s" % f(energy),
			"omni_range = %s" % f(rng),
			"shadow_enabled = %s" % ("true" if shadow else "false"),
		]
		scene.node(name, "OmniLight3D", "Lights", props)


MOON_ORIGIN: tuple[float, float, float] = (2.75, 3.4, 1.5)   # fora da casa, acima do quintal
MOON_TARGET: tuple[float, float, float] = (2.75, 0.0, -1.0)   # piso da lavanderia, sob a janela
MOON_COLOR: tuple[float, float, float] = (0.55, 0.66, 0.82)
MOON_ENERGY: float = 2.0
MOON_RANGE_M: float = 7.0
MOON_ANGLE_DEG: float = 28.0


def moon_transform() -> str:
	"""Transform3D de um SpotLight3D em MOON_ORIGIN apontando a MOON_TARGET (a luz olha para -Z local)."""
	o: tuple[float, float, float] = MOON_ORIGIN
	t: tuple[float, float, float] = MOON_TARGET
	d: tuple[float, float, float] = (t[0] - o[0], t[1] - o[1], t[2] - o[2])
	n: float = math.sqrt(sum(c * c for c in d))
	z: tuple[float, float, float] = (-d[0] / n, -d[1] / n, -d[2] / n)
	up: tuple[float, float, float] = (0.0, 1.0, 0.0)
	x: tuple[float, float, float] = (up[1] * z[2] - up[2] * z[1], up[2] * z[0] - up[0] * z[2], up[0] * z[1] - up[1] * z[0])
	nx: float = math.sqrt(sum(c * c for c in x))
	x = (x[0] / nx, x[1] / nx, x[2] / nx)
	y: tuple[float, float, float] = (z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0])
	vals: list[str] = [f(x[0]), f(y[0]), f(z[0]), f(x[1]), f(y[1]), f(z[1]), f(x[2]), f(y[2]), f(z[2]), f(o[0]), f(o[1]), f(o[2])]
	return "Transform3D(%s)" % ", ".join(vals)


def build_fog(scene: Scene) -> None:
	"""Névoa por cômodo (FogVolume), nunca global (ART_DIRECTION §4)."""
	scene.node("Fog", "Node3D", "")
	for room_id, (x0, x1, z0, z1, _surface) in ROOMS.items():
		mat_id: str = scene.sub_res("FogMaterial", ["density = %s" % f(FOG_DENSITY), "albedo = %s" % color(FOG_ALBEDO)])
		props: list[str] = [
			"position = %s" % vec((x0 + x1) / 2, WALL_H / 2, (z0 + z1) / 2),
			"shape = 3",
			"size = %s" % vec(x1 - x0, WALL_H, z1 - z0),
			"material = SubResource(\"%s\")" % mat_id,
		]
		scene.node("Fog_" + room_id, "FogVolume", "Fog", props)


def build_rooms(scene: Scene) -> None:
	"""RoomVolume (components/acoustics/room_volume.gd): volume piso a teto de cada cômodo, quintal sem teto."""
	script_id: str = scene.ext_res("Script", "res://components/acoustics/room_volume.gd")
	scene.node("RoomVolumes", "Node3D", "")
	all_rooms: dict[str, tuple[float, float, float, float, str]] = dict(ROOMS)
	all_rooms["quintal"] = QUINTAL
	for room_id, (x0, x1, z0, z1, _surface) in all_rooms.items():
		floor_db, reverb = ROOM_ACOUSTICS[room_id]
		height: float = WALL_H
		props: list[str] = [
			"position = %s" % vec((x0 + x1) / 2, WALL_H / 2, (z0 + z1) / 2),
			"collision_layer = 128",
			"collision_mask = 4",
			"script = ExtResource(\"%s\")" % script_id,
			"room_id = %s" % sname(room_id),
			"ambient_floor_db = %s" % f(floor_db),
			"reverb_bus = %s" % sname(reverb),
		]
		area: str = scene.node("RoomVolume_" + room_id, "Area3D", "RoomVolumes", props, ["room_volume"])
		shape_id: str = scene.sub_res("BoxShape3D", ["size = %s" % vec(x1 - x0, height, z1 - z0)])
		scene.node("Shape", "CollisionShape3D", area, ["shape = SubResource(\"%s\")" % shape_id])


def build_openings(scene: Scene) -> None:
	"""door_slot (Openings) e portal (Portals) por porta. O portal aponta para o nó da Door que o LevelSlots cria."""
	portal_script: str = scene.ext_res("Script", "res://components/acoustics/portal.gd")
	scene.node("Openings", "Node3D", "")
	scene.node("Portals", "Node3D", "")
	for item in OPENINGS:
		door_id: str = str(item["door_id"])
		axis: str = str(item["axis"])
		fixed: float = float(item["fixed"])  # type: ignore[arg-type]
		center: float = float(item["center"])  # type: ignore[arg-type]
		if axis == "x":
			pos: tuple[float, float, float] = (fixed, DOOR_SLOT_H, center)
			rot_y: float = 0.0
		else:
			pos = (center, DOOR_SLOT_H, fixed)
			rot_y = 90.0
		door_props: list[str] = [
			"position = %s" % vec(*pos),
			"rotation_degrees = %s" % vec(0.0, rot_y, 0.0),
			"metadata/door_id = %s" % sname(door_id),
			"metadata/start_state = %s" % sname(str(item["state"])),
			"metadata/opening_width_m = %s" % f(DOOR_W),
		]
		scene.node("DoorSlot_" + door_id, "Marker3D", "Openings", door_props, ["door_slot"])
		portal_id: str = "portal_" + door_id[len("door_"):]
		portal_props: list[str] = [
			"position = %s" % vec(*pos),
			"script = ExtResource(\"%s\")" % portal_script,
			"portal_id = %s" % sname(portal_id),
			"room_a = %s" % sname(str(item["room_a"])),
			"room_b = %s" % sname(str(item["room_b"])),
			"door = NodePath(\"../../Openings/DoorSlot_%s/%s\")" % (door_id, door_id),
		]
		scene.node("Portal_" + portal_id, "Node3D", "Portals", portal_props, ["portal"])


def marker(scene: Scene, name: str, parent: str, pos: tuple[float, float, float], groups: list[str],
		meta: list[tuple[str, object]], rot_y: float = 0.0) -> None:
	props: list[str] = ["position = %s" % vec(*pos)]
	if rot_y != 0.0:
		props.append("rotation_degrees = %s" % vec(0.0, rot_y, 0.0))
	for key, value in meta:
		props.append("metadata/%s = %s" % (key, meta_value(value)))
	scene.node(name, "Marker3D", parent, props, groups)


def build_markers(scene: Scene) -> None:
	scene.node("Pickups", "Node3D", "")
	for item in PICKUPS:
		meta: list[tuple[str, object]] = [("persist_id", item["persist_id"]), ("item_id", item["item_id"]), ("room", item["room"])]
		if item["approach"] is not None:
			meta.append(("approach", item["approach"]))
		marker(scene, str(item["node"]), "Pickups", item["position"], ["pickup_slot"], meta)  # type: ignore[arg-type]

	scene.node("Hideables", "Node3D", "")
	for item in HIDEABLES:
		pid: str = str(item["persist_id"])
		meta = [("persist_id", pid), ("hide_type", item["hide_type"]), ("room", item["room"]), ("approach", item["approach"])]
		marker(scene, "HideSlot_" + pid, "Hideables", item["position"], ["hideable_slot"], meta,  # type: ignore[arg-type]
			float(item["rot_y"]))  # type: ignore[arg-type]

	scene.node("Clues", "Node3D", "")
	for item in CLUES:
		meta = [("clue_id", item["clue_id"]), ("kind", item["kind"]), ("room", item["room"]),
			("subtitle_key", item["subtitle_key"]), ("voice_id", item["voice_id"])]
		if item["approach"] is not None:
			meta.append(("approach", item["approach"]))
		marker(scene, "Clue_" + str(item["clue_id"]).replace("-", "_"), "Clues", item["position"],  # type: ignore[arg-type]
			["clue_point"], meta)

	scene.node("Objectives", "Node3D", "")
	for index, item in enumerate(OBJECTIVE_TRIGGERS):
		meta: list[tuple[str, object]] = [("objective_id", item["objective_id"]), ("trigger", item["trigger"])]
		for key in ("target", "requires", "unlocks", "event", "events", "route", "event_short", "event_long", "kind", "room"):
			if key in item:
				meta.append((key, item[key]))
		groups: list[str] = ["objective_trigger"]
		if item["trigger"] == "exit_zone":
			meta.append(("radius_m", EXIT_RADIUS_M))
			groups.append("exit_zone")
		name: str = "Objetivo_%02d_%s" % (index, item["objective_id"])
		marker(scene, name, "Objectives", item["position"], groups, meta)  # type: ignore[arg-type]

	scene.node("FallPoints", "Node3D", "")
	for item in FALL_POINTS:
		meta = [("fall_id", item["fall_id"]), ("height_m", item["height_m"]), ("room", item["room"])]
		marker(scene, "Fall_" + str(item["fall_id"]), "FallPoints", item["position"],  # type: ignore[arg-type]
			["fall_point"], meta)


def link_ends(item: dict[str, object]) -> tuple[tuple[float, float, float], tuple[float, float, float]]:
	"""Pontas do NavigationLink3D de uma abertura, a 0,6 m de cada lado do centro do vão, no piso (como na sandbox)."""
	fixed: float = float(item["fixed"])  # type: ignore[arg-type]
	center: float = float(item["center"])  # type: ignore[arg-type]
	if str(item["axis"]) == "x":
		return ((fixed - 0.6, 0.0, center), (fixed + 0.6, 0.0, center))
	return ((center, 0.0, fixed - 0.6), (center, 0.0, fixed + 0.6))


def build_navigation(scene: Scene) -> None:
	nav_id: str = scene.ext_res("NavigationMesh", NAVMESH_RES)
	scene.node("NavigationRegion", "NavigationRegion3D", "", ["navigation_mesh = ExtResource(\"%s\")" % nav_id])
	scene.node("NavLinks", "Node3D", "")
	for item in OPENINGS:
		if not bool(item["nav"]):
			continue
		door_id: str = str(item["door_id"])
		start, end = link_ends(item)
		props: list[str] = [
			"start_position = %s" % vec(*start),
			"end_position = %s" % vec(*end),
			"bidirectional = true",
			"enabled = true",
			"metadata/door_id = %s" % sname(door_id),
		]
		scene.node("NavLink_" + door_id, "NavigationLink3D", "NavLinks", props)
	scene.node("Patrol", "Node3D", "")
	for order, (room_id, pos) in enumerate(OBSERVER_ROUTE):
		props = [
			"position = %s" % vec(*pos),
			"metadata/route_id = %s" % sname(OBSERVER_ROUTE_ID),
			"metadata/order = %d" % order,
			"metadata/room = %s" % sname(room_id),
		]
		scene.node("PatrolPoint_%02d" % order, "Marker3D", "Patrol", props, ["patrol_point"])
	scene.node("EnemySpawn", "Node3D", "")
	spawn_props: list[str] = [
		"position = %s" % vec(*OBSERVER_SPAWN),
		"metadata/enemy_id = %s" % sname(OBSERVER_ID),
		"metadata/profile = %s" % sname(OBSERVER_PROFILE),
		"metadata/route_id = %s" % sname(OBSERVER_ROUTE_ID),
	]
	scene.node("EnemySpawn_observer", "Marker3D", "EnemySpawn", spawn_props, ["enemy_slot"])


def ensure_navmesh_file() -> None:
	"""Cria o .tres vazio se faltar, para a cena carregar antes do bake. O bake o preenche."""
	if os.path.exists(NAVMESH_PATH):
		return
	os.makedirs(os.path.dirname(NAVMESH_PATH), exist_ok=True)
	with open(NAVMESH_PATH, "w", encoding="utf-8", newline="\n") as handle:
		handle.write("[gd_resource type=\"NavigationMesh\" format=3]\n\n[resource]\n")


def build_player(scene: Scene) -> None:
	scene.node("PlayerSpawn", "Marker3D", "", ["position = %s" % vec(*PLAYER_SPAWN)])
	player_ext: str = scene.ext_res("PackedScene", "res://components/player/player.tscn")
	scene.node("Player", "", "", ["position = %s" % vec(*PLAYER_SPAWN)], None, player_ext)


def build_environment(scene: Scene) -> None:
	env_id: str = scene.sub_res("Environment", [
		"background_mode = 1",
		"background_color = Color(0.0549, 0.0549, 0.0706, 1)",
		"ambient_light_source = 2",
		"ambient_light_color = Color(0.05, 0.05, 0.07, 1)",
		"ambient_light_energy = %s" % f(AMBIENT_ENERGY),
		"tonemap_mode = 3",
		"ssao_enabled = true",
		"volumetric_fog_enabled = true",
		"volumetric_fog_density = 0.0",
		"volumetric_fog_albedo = %s" % color(FOG_ALBEDO),
	])
	scene.node("World", "WorldEnvironment", "", ["environment = SubResource(\"%s\")" % env_id])


# F5-006 (Art & Environment): props de ambientação. Só malhas, SEM colisor (a colisão é a do greybox, intacta).
# Cada prop tem a origem no centro do volume greybox que ele veste (ou no ponto indicado em PROP_PLACEMENTS).
# Partes: (nome, centro local, tamanho, material). Os valores são em metros, no sistema local do prop.
PropPart = tuple[str, tuple[float, float, float], tuple[float, float, float], str]
PROP_DEFS: dict[str, list[PropPart]] = {
	# Geladeira (greybox 1,0 x 1,8 x 0,8): face da sala a -X. Foto na porta (CLUE-C1-02, em (12,4; 1,2; -11,4)).
	"prop_geladeira": [
		("Costura_porta", (-0.503, 0.2, 0.0), (0.006, 0.012, 0.8), "plastic"),
		("Puxador", (-0.52, 0.45, 0.32), (0.04, 0.4, 0.03), "chrome"),
		("Foto_cliente", (-0.505, 0.3, 0.0), (0.01, 0.16, 0.12), "paper"),
	],
	# Secretária eletrônica sobre o aparador (topo em 0,8 m). CLUE-C1-03 fica em cima dela.
	"prop_secretaria": [
		("Corpo", (0.0, 0.045, 0.0), (0.22, 0.09, 0.16), "plastic"),
		("Fita", (0.0, 0.0925, 0.0), (0.11, 0.004, 0.07), "chrome"),
	],
	# Estante da sala (1,6 x 1,8 x 0,4), face da sala a +Z: prateleiras e livros.
	"prop_estante": [
		("Prateleira_0", (0.0, -0.84, 0.22), (1.6, 0.03, 0.06), "furniture"),
		("Prateleira_1", (0.0, -0.42, 0.22), (1.6, 0.03, 0.06), "furniture"),
		("Prateleira_2", (0.0, 0.0, 0.22), (1.6, 0.03, 0.06), "furniture"),
		("Prateleira_3", (0.0, 0.42, 0.22), (1.6, 0.03, 0.06), "furniture"),
		("Prateleira_4", (0.0, 0.84, 0.22), (1.6, 0.03, 0.06), "furniture"),
		("Livro_0a", (-0.62, -0.725, 0.1), (0.07, 0.2, 0.14), "book_muted"),
		("Livro_0b", (-0.53, -0.725, 0.1), (0.06, 0.2, 0.14), "book_slate"),
		("Livro_0c", (-0.45, -0.725, 0.1), (0.08, 0.2, 0.14), "book_muted"),
		("Livro_0d", (0.2, -0.725, 0.1), (0.07, 0.2, 0.14), "book_slate"),
		("Livro_1a", (-0.6, -0.305, 0.1), (0.07, 0.2, 0.14), "book_slate"),
		("Livro_1b", (0.3, -0.305, 0.1), (0.06, 0.2, 0.14), "book_muted"),
		("Livro_2a", (-0.55, 0.115, 0.1), (0.08, 0.2, 0.14), "book_muted"),
		("Livro_2b", (-0.3, 0.115, 0.1), (0.06, 0.2, 0.14), "book_slate"),
		("Livro_3a", (0.45, 0.535, 0.1), (0.07, 0.2, 0.14), "book_slate"),
	],
	# Cama do quarto (estrado greybox em (1,4; 0,85 de topo)): colchão, travesseiro e manta (sem colisor).
	"prop_cama_roupa": [
		("Colchao", (0.0, 0.08, 0.0), (1.95, 0.16, 2.6), "bedding"),
		("Travesseiro", (0.0, 0.22, -0.95), (0.5, 0.12, 0.36), "paper"),
		("Manta", (0.0, 0.2, 0.45), (2.0, 0.06, 1.3), "bedding"),
	],
	# Guarda-roupa (2,2 x 2,0 x 0,9), face do quarto a +Z: vão das portas, puxadores e cornija.
	"prop_guarda_roupa": [
		("Costura_portas", (0.0, 0.0, 0.455), (0.012, 1.9, 0.01), "plastic"),
		("Puxador_esq", (-0.1, -0.15, 0.47), (0.03, 0.2, 0.03), "chrome"),
		("Puxador_dir", (0.1, -0.15, 0.47), (0.03, 0.2, 0.03), "chrome"),
		("Cornija", (0.0, 1.04, 0.0), (2.24, 0.08, 0.94), "furniture"),
	],
	# Pia do banheiro (1,1 x 0,9 x 0,6), topo em +0,45 local: torneira. A cuba não é modelada (o greybox é sólido).
	"prop_pia": [
		("Torneira_haste", (0.0, 0.66, -0.22), (0.03, 0.22, 0.03), "chrome"),
		("Torneira_bico", (0.0, 0.77, -0.14), (0.03, 0.03, 0.14), "chrome"),
	],
	# Bancada da cozinha (1,6 x 0,9 x 0,6): tampo de pedra, vão das portas e puxadores.
	"prop_bancada": [
		("Tampo", (0.0, 0.475, 0.0), (1.66, 0.05, 0.66), "counter"),
		("Costura_portas", (0.0, 0.0, 0.303), (0.008, 0.8, 0.006), "plastic"),
		("Puxador_esq", (-0.1, 0.2, 0.33), (0.2, 0.025, 0.03), "chrome"),
		("Puxador_dir", (0.1, 0.2, 0.33), (0.2, 0.025, 0.03), "chrome"),
	],
}
# Onde cada prop entra no nível: (nó, arquivo sem extensão, posição).
PROP_PLACEMENTS: list[tuple[str, str, tuple[float, float, float]]] = [
	("Geladeira_detalhes", "prop_geladeira", (13.3, 0.9, -11.4)),
	("Secretaria_eletronica", "prop_secretaria", (5.25, 0.8, -3.65)),
	("Estante_detalhes", "prop_estante", (4.4, 0.9, -5.98)),
	("Cama_roupa", "prop_cama_roupa", (1.4, 0.6, -9.6)),
	("Guarda_roupa_detalhes", "prop_guarda_roupa", (4.5, 1.0, -10.86)),
	("Pia_detalhes", "prop_pia", (10.35, 0.45, -6.3)),
	("Bancada_detalhes", "prop_bancada", (10.0, 0.45, -11.5)),
]


def luminaire_parts(drop: float) -> list[PropPart]:
	"""Luminária de teto: cúpula e lâmpada na posição da luz (origem), fio até o teto (drop = altura até 3,0 m)."""
	return [
		("Cupula", (0.0, 0.04, 0.0), (0.24, 0.1, 0.24), "lamp_shade"),
		("Lampada", (0.0, -0.03, 0.0), (0.12, 0.06, 0.12), "lamp_bulb"),
		("Fio", (0.0, (0.09 + drop) / 2, 0.0), (0.02, drop - 0.09, 0.02), "plastic"),
	]


def luminaire_name(drop: float) -> str:
	return "prop_luminaria_teto_%03d" % int(round(drop * 100))


def luminaire_drops() -> list[float]:
	"""Alturas de fio distintas entre as luzes internas (a luz do quintal não tem teto: sem luminária)."""
	drops: set[float] = set()
	for _name, room, pos, _rgb, _energy, _rng, _shadow in LIGHTS:
		if room != "quintal":
			drops.add(round(CEILING_BOTTOM_Y - pos[1], 3))
	return sorted(drops)


def prop_text(parts: list[PropPart]) -> str:
	"""Cena de prop: raiz Node3D e uma MeshInstance3D por parte. Sem CollisionShape3D, de propósito."""
	prop: Scene = Scene()
	prop.node("Prop", "Node3D", "")
	for part_name, center, size, mat_key in parts:
		mesh_id: str = prop.sub_res("BoxMesh", ["size = %s" % vec(*size)])
		mat_id: str = prop.ext_res("Material", MAT_PATHS[mat_key])
		prop.node(part_name, "MeshInstance3D", "", ["position = %s" % vec(*center),
			"mesh = SubResource(\"%s\")" % mesh_id, "material_override = ExtResource(\"%s\")" % mat_id])
	return prop.text()


def write_props(root: str) -> list[str]:
	out_dir: str = os.path.join(root, "game", "content", "props", "ch1")
	os.makedirs(out_dir, exist_ok=True)
	files: dict[str, list[PropPart]] = dict(PROP_DEFS)
	for drop in luminaire_drops():
		files[luminaire_name(drop)] = luminaire_parts(drop)
	written: list[str] = []
	for name in sorted(files):
		path: str = os.path.join(out_dir, name + ".tscn")
		with open(path, "w", encoding="utf-8", newline="\n") as handle:
			handle.write(prop_text(files[name]))
		written.append(path)
	return written


def build_props(scene: Scene) -> None:
	"""Props visuais (PROP_PLACEMENTS) e luminárias de teto (fonte visível de cada luz interna, ART_DIRECTION §8)."""
	scene.node("Props", "Node3D", "")
	for node_name, prop_file, pos in PROP_PLACEMENTS:
		ext_id: str = scene.ext_res("PackedScene", PROP_RES_DIR + prop_file + ".tscn")
		scene.node(node_name, "", "Props", ["position = %s" % vec(*pos)], None, ext_id)
	for light_name, room, pos, _rgb, _energy, _rng, _shadow in LIGHTS:
		if room == "quintal":
			continue
		drop: float = round(CEILING_BOTTOM_Y - pos[1], 3)
		ext_id = scene.ext_res("PackedScene", PROP_RES_DIR + luminaire_name(drop) + ".tscn")
		scene.node("Luminaria_" + light_name, "", "Props", ["position = %s" % vec(*pos)], None, ext_id)


def hinge_of(item: dict[str, object]) -> tuple[float, float]:
	"""Dobradiça no plano (x, z), como o LevelSlots a monta: borda -Z do vão em coordenadas locais do slot."""
	fixed: float = float(item["fixed"])  # type: ignore[arg-type]
	center: float = float(item["center"])  # type: ignore[arg-type]
	if str(item["axis"]) == "x":
		return (fixed, center - HINGE_INSET)
	return (center - HINGE_INSET, fixed)


def check_layout() -> list[str]:
	"""Verificações do próprio gerador: a planta tem de bater com as regras de F5-001. Devolve as falhas."""
	problems: list[str] = []
	hinges: dict[str, tuple[float, float]] = {str(o["door_id"]): hinge_of(o) for o in OPENINGS}
	for route_index, (room_id, point) in enumerate(OBSERVER_ROUTE):
		for door_id, hinge in hinges.items():
			dist: float = math.hypot(point[0] - hinge[0], point[2] - hinge[1])
			if dist < MIN_PATROL_HINGE_M:
				problems.append("ponto de patrulha %d (%s) a %.2f m da dobradiça de %s" % (route_index, room_id, dist, door_id))
		inside: bool = False
		for x0, x1, z0, z1, _s in list(ROOMS.values()) + [QUINTAL]:
			if x0 <= point[0] <= x1 and z0 <= point[2] <= z1:
				inside = True
		if not inside:
			problems.append("ponto de patrulha %d fora dos cômodos" % route_index)
	for item in HIDEABLES:
		if item["approach"] is None:
			problems.append("esconderijo sem approach")
	ids: list[str] = [str(p["persist_id"]) for p in PICKUPS] + [str(h["persist_id"]) for h in HIDEABLES]
	if len(set(ids)) != len(ids):
		problems.append("persist_id repetido entre recursos e esconderijos")
	return problems


def build() -> str:
	scene: Scene = Scene()
	scene.node("Ch1Terreo", "Node3D", "")
	build_environment(scene)
	build_geometry(scene)
	build_lights(scene)
	build_props(scene)
	build_fog(scene)
	build_rooms(scene)
	build_openings(scene)
	build_markers(scene)
	build_navigation(scene)
	build_player(scene)
	return scene.text()


def main() -> int:
	problems: list[str] = check_layout()
	if problems:
		for line in problems:
			print("FALHA no layout: " + line, file=sys.stderr)
		return 1
	ensure_navmesh_file()
	for path in write_props(ROOT):
		print("escrito: " + path)
	text: str = build()
	os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
	with open(OUT_PATH, "w", encoding="utf-8", newline="\n") as handle:
		handle.write(text)
	print("escrito: " + OUT_PATH + " (%d bytes)" % len(text.encode("utf-8")))
	return 0


if __name__ == "__main__":
	sys.exit(main())
