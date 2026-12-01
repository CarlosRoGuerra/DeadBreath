#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""DEAD BREATH - vozes provisórias das pistas do capítulo 1 (F5-007b, D5-10).

Três clips procedurais, determinísticos, com o registro de cada falante e sem palavras reconhecíveis:
  - voice_clue_c1_01_intruders (CLUE-C1-01): conversa ouvida na sala, dois homens alternando
    (Vitor, voz mais grave; Nando, mais aguda). Conversa: banda de voz à distância.
  - voice_clue_c1_03_bianca (CLUE-C1-03): mensagem da secretária eletrônica, voz feminina (Bianca)
    com banda de telefone (320 Hz a 2,9 kHz) e um chiado leve de fita. É um aparelho: classe de
    alto-falante pequeno, -8 dB em relação a uma conversa de mesma classe.
  - voice_clue_c1_04_rocha (CLUE-C1-04): um homem (Rocha), tom de ordem: sílabas curtas, oclusivas
    mais fortes, final em queda. Conversa ouvida no corredor.

A fala completa fica na legenda (chaves clue.c1_01, clue.c1_03, clue.c1_04 em
content/data/subtitles/subtitles_pt_br.json). Os ids de som e as chaves são estáveis: quando houver
gravação real, troca-se o WAV com o mesmo nome e o mesmo manifesto (ver Docs/Design/AUDIO_DESIGN.md).

Reusa as primitivas DSP de world_synth.py (que por sua vez usa body_synth.py): fonte glotal com contorno
de altura, formantes que deslizam entre vogais, aspiração e oclusivas em rajada. Só biblioteca padrão.

Regras (como em world_synth):
  - WAV 16 bits mono 44,1 kHz; PCM (o .wav.import deve ter compress/mode=0; ver --patch-imports);
  - semente por arquivo: SHA-256 de "DEADBREATH|F5-007b|v1|<nome>" (independe da versão do Python);
  - RMS de referência -24 dBFS (classe one_shot); o alto-falante pequeno sai em -32 dBFS; pico <= -3 dBFS;
  - a banda (faixa que contém 90 % da potência, de 5 % a 95 %) é medida no int16 e gravada no manifesto.

Uso:
    python tools/audio/clue_voices_synth.py                  (grava em game/content/audio/voice_clues)
    python tools/audio/clue_voices_synth.py --out <pasta>    (outra pasta, p. ex. temporária)
    python tools/audio/clue_voices_synth.py --patch-imports  (ajusta os .wav.import criados pelo Godot)
"""

import argparse
import hashlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import body_synth as bs  # noqa: E402
import world_synth as ws  # noqa: E402

GENERATOR_VERSION = "f5-007b.1"
SEED_BASE = "DEADBREATH|F5-007b|v1"
SR = bs.SR
REPO_ROOT = bs.REPO_ROOT
DEFAULT_OUT = os.path.join(REPO_ROOT, "game", "content", "audio", "voice_clues")

ONE_SHOT_RMS_DBFS = -24.0
DEVICE_OFFSET_DB = -8.0  # alto-falante pequeno da secretária: -8 dB em relação a uma conversa
PEAK_CEILING_DBFS = -3.0
ROOM_TONE_REL_DB = -40.0  # ruído de sala, abaixo da voz (conversas)
TAPE_HISS_REL_DB = -30.0  # chiado de fita, abaixo da voz (secretária)
BAND_FFT = 1024
BAND_EDGE_DB = -30.0  # registro: frequências até 30 dB abaixo do pico do espectro

# Emissão proposta no mundo (dB, escala de NoiseLevels). NÃO está ligada ao jogo ainda: ver AUDIO_DESIGN.
EMISSION_PROPOSAL_DB = {"c1_01": 55.0, "c1_03": 45.0, "c1_04": 60.0}

SPEAKERS = {
    "Vitor": dict(base=118.0, asp=0.10, stop_amp=0.45),
    "Nando": dict(base=165.0, asp=0.14, stop_amp=0.45),
    "Rocha": dict(base=102.0, asp=0.06, stop_amp=0.62),
    "Bianca": dict(base=212.0, asp=0.12, stop_amp=0.45),
}

STOP_FREQ = {"t": 3800.0, "d": 3000.0, "k": 2100.0, "g": 1900.0, "p": 1100.0, "b": 1000.0}
FRIC_FREQ = {"s": 5200.0, "f": 3000.0}
NASAL_ONSETS = ("m", "n", "l", "r")

# Tokens: ("syl", falante, onset, vogal ["a" ou "a>i"], duração s, altura inicial × base, altura final × base)
#         ("pause", s) | ("breath", s)
CLIPS = [
    dict(
        name="voice_clue_c1_01_intruders",
        clue_id="CLUE-C1-01",
        subtitle_key="clue.c1_01",
        setting="conversation",
        speaker_list=["Vitor", "Nando"],
        seed_tag="c1_01",
        lp_hz=4200.0,
        hp_hz=110.0,
        tokens=[
            ("pause", 0.35), ("breath", 0.25),
            ("syl", "Vitor", "n", "a", 0.15, 1.00, 1.02),
            ("syl", "Vitor", "", "o", 0.12, 1.02, 0.96),
            ("syl", "Vitor", "", "e", 0.10, 1.00, 0.98),
            ("syl", "Vitor", "", "i", 0.11, 1.04, 1.00),
            ("syl", "Vitor", "s", "o", 0.13, 1.00, 0.96),
            ("syl", "Vitor", "", "a", 0.10, 1.00, 1.00),
            ("syl", "Vitor", "k", "i", 0.17, 1.02, 0.90),
            ("pause", 0.22),
            ("syl", "Vitor", "", "a", 0.09, 1.00, 1.00),
            ("syl", "Vitor", "k", "o", 0.13, 1.00, 1.00),
            ("syl", "Vitor", "s", "a", 0.13, 1.00, 0.98),
            ("syl", "Vitor", "t", "a", 0.17, 1.04, 1.00),
            ("syl", "Vitor", "n", "o", 0.10, 0.98, 0.96),
            ("syl", "Vitor", "p", "a>i", 0.20, 1.00, 1.00),
            ("syl", "Vitor", "n", "e", 0.10, 1.00, 0.96),
            ("syl", "Vitor", "l", "e", 0.22, 0.98, 0.80),
            ("pause", 0.40),
            ("syl", "Nando", "l", "e", 0.14, 1.00, 1.02),
            ("syl", "Nando", "b", "a", 0.12, 1.04, 1.04),
            ("syl", "Nando", "d", "a", 0.10, 1.04, 1.02),
            ("syl", "Nando", "p", "a", 0.14, 1.04, 1.06),
            ("syl", "Nando", "t", "a", 0.22, 1.08, 1.30),
            ("pause", 0.50),
        ],
        subtitle_text="[Vitor] Não é isso aqui, a coisa tá no painel.\n[Nando] Lembra da planta?",
    ),
    dict(
        name="voice_clue_c1_03_bianca",
        clue_id="CLUE-C1-03",
        subtitle_key="clue.c1_03",
        setting="device",
        speaker_list=["Bianca"],
        seed_tag="c1_03",
        lp_hz=2900.0,
        hp_hz=330.0,
        tokens=[
            ("pause", 0.25),
            ("syl", "Bianca", "p", "a>i", 0.26, 1.04, 1.00),
            ("pause", 0.14),
            ("syl", "Bianca", "", "o", 0.10, 1.02, 1.00),
            ("syl", "Bianca", "s", "e", 0.12, 1.00, 0.98),
            ("syl", "Bianca", "n", "o", 0.18, 0.98, 0.90),
            ("syl", "Bianca", "n", "a>o", 0.22, 1.04, 1.00),
            ("syl", "Bianca", "", "a", 0.10, 1.00, 1.00),
            ("syl", "Bianca", "t", "e", 0.10, 1.00, 1.00),
            ("syl", "Bianca", "d", "i", 0.14, 1.00, 0.96),
            ("syl", "Bianca", "m", "a>i", 0.26, 1.00, 0.92),
            ("pause", 0.22),
            ("syl", "Bianca", "m", "e", 0.10, 1.02, 1.00),
            ("syl", "Bianca", "l", "i", 0.12, 1.00, 1.00),
            ("syl", "Bianca", "g", "a", 0.26, 0.98, 0.80),
            ("pause", 0.60),
        ],
        subtitle_text="[Bianca] Pai, o senhor não atende mais, me liga.",
    ),
    dict(
        name="voice_clue_c1_04_rocha",
        clue_id="CLUE-C1-04",
        subtitle_key="clue.c1_04",
        setting="conversation",
        speaker_list=["Rocha"],
        seed_tag="c1_04",
        lp_hz=3800.0,
        hp_hz=110.0,
        tokens=[
            ("pause", 0.30),
            ("syl", "Rocha", "", "e", 0.10, 1.00, 1.00),
            ("syl", "Rocha", "s", "a", 0.12, 1.00, 1.02),
            ("syl", "Rocha", "k", "a", 0.12, 1.02, 1.00),
            ("syl", "Rocha", "s", "a", 0.14, 1.00, 0.96),
            ("syl", "Rocha", "t", "e", 0.14, 1.00, 1.00),
            ("syl", "Rocha", "l", "o", 0.14, 1.00, 1.02),
            ("syl", "Rocha", "t", "a", 0.12, 1.02, 1.00),
            ("syl", "Rocha", "d", "e", 0.08, 1.00, 1.00),
            ("syl", "Rocha", "f", "u", 0.14, 1.02, 1.00),
            ("syl", "Rocha", "g", "a", 0.20, 1.00, 0.84),
            ("pause", 0.22),
            ("syl", "Rocha", "n", "a>o", 0.16, 1.02, 1.00),
            ("syl", "Rocha", "f", "i", 0.12, 1.00, 1.00),
            ("syl", "Rocha", "k", "a", 0.14, 1.00, 0.98),
            ("syl", "Rocha", "p", "a", 0.12, 1.00, 1.00),
            ("syl", "Rocha", "l", "a", 0.12, 1.00, 0.98),
            ("syl", "Rocha", "d", "o", 0.16, 0.98, 0.84),
            ("syl", "Rocha", "n", "a", 0.09, 1.00, 1.00),
            ("syl", "Rocha", "p", "o", 0.12, 0.96, 0.96),
            ("syl", "Rocha", "t", "a", 0.24, 0.96, 0.78),
            ("pause", 0.60),
        ],
        subtitle_text="[Rocha] Essa casa tem rota de fuga, não fica parado na porta.",
    ),
]


def seed_for(name):
    """Semente de 64 bits derivada do nome (SHA-256 com a base deste gerador)."""
    digest = hashlib.sha256((SEED_BASE + "|" + name).encode("utf-8")).digest()
    return int.from_bytes(digest[:8], "little")


def sha256_file(path):
    return bs.sha256_file(path)


def n_of(seconds):
    return int(round(seconds * SR))


def _gap(seconds):
    return [0.0] * n_of(seconds)


HARMONICS = 24  # fonte mais aberta que a de world_synth (9 harmônicos): fala à distância tem energia até ~4 kHz
GLOTTAL_EXPONENT = 0.8  # amplitude 1/k^0,8 (world_synth usa 1,1, espectro escuro demais para medir registro)
FORMANT_WEIGHTS = (1.0, 0.9, 0.6)  # F1, F2, F3 (world_synth: 1,0 / 0,6 / 0,3)
ASPIRATION_HZ = 2400.0  # centro do ruído de aspiração (world_synth: 1800 Hz)


def _vseg(rng, dur, f0a, f0b, va, vb, asp, drive):
    """Trecho sonoro com fonte glotal mais aberta (ver HARMONICS). Mesmo modelo de ws._vseg."""
    n = n_of(dur)
    nb = bs.blocks(n)
    glot = bs.unit(bs.harmonic_source(bs.lin(f0a, f0b, n), HARMONICS, rng, GLOTTAL_EXPONENT))
    fa = ws.VOICE_FORMANTS[va]
    fb = ws.VOICE_FORMANTS[vb]
    forms = [(fa[k], fb[k], 4.0, FORMANT_WEIGHTS[k]) for k in range(3)]
    vowel = bs.formant_mix(glot, nb, forms)
    hiss = bs.unit(bs.biquad(bs.white(rng, n), "bp", bs.const(ASPIRATION_HZ, nb), 0.8))
    sig = [(1.0 - asp) * vowel[i] + asp * hiss[i] for i in range(n)]
    env = bs.tcurve([(0.0, 0.0), (0.015, 1.0), (dur - 0.02, 1.0), (dur, 0.0)], dur, n)
    return [sig[i] * env[i] for i in range(n)]


def _fric(rng, freq, dur, amp):
    """Consoante fricativa: ruído passa-faixa com envelope curto."""
    n = n_of(dur)
    nb = bs.blocks(n)
    x = bs.unit(bs.biquad(bs.white(rng, n), "bp", bs.const(freq, nb), 1.2))
    env = bs.tcurve([(0.0, 0.0), (0.008, 1.0), (dur - 0.02, 1.0), (dur, 0.0)], dur, n)
    return [amp * x[i] * env[i] for i in range(n)]


def _breath(rng, dur):
    """Respiração curta entre as falas: ruído passa-faixa com pico no meio."""
    n = n_of(dur)
    nb = bs.blocks(n)
    x = bs.unit(bs.biquad(bs.white(rng, n), "bp", bs.const(1400.0, nb), 0.9))
    env = bs.tcurve([(0.0, 0.0), (dur * 0.4, 1.0), (dur, 0.0)], dur, n)
    return [0.06 * x[i] * env[i] for i in range(n)]


def _syllable(rng, spk, onset, vowel, dur, m0, m1):
    """Uma sílaba: consoante (oclusiva, fricativa ou nasal) e o núcleo vocálico com contorno de altura."""
    base = spk["base"]
    parts = []
    if onset in STOP_FREQ:
        parts.append(_gap(0.03))
        parts.append(ws._vstop(rng, STOP_FREQ[onset], spk["stop_amp"]))
    elif onset in FRIC_FREQ:
        parts.append(_fric(rng, FRIC_FREQ[onset], 0.085, 0.35))
    elif onset in NASAL_ONSETS:
        parts.append(_vseg(rng, 0.045, base * m0, base * m0, "m", vowel.split(">")[0], spk["asp"] * 0.3, 0.0))
    va, vb = (vowel.split(">") + [vowel])[:2]
    parts.append(_vseg(rng, dur, base * m0, base * m1, va, vb, spk["asp"], 0.0))
    out = []
    for part in parts:
        out.extend(part)
    return out


def _render_tokens(rng, clip):
    """Concatena os tokens da fala. A altura base de cada falante tem um desvio pequeno por clip (2 %)."""
    bases = {}
    for who in clip["speaker_list"]:
        spk = dict(SPEAKERS[who])
        spk["base"] = spk["base"] * (1.0 + 0.02 * rng.bipolar())
        bases[who] = spk
    sig = []
    for tok in clip["tokens"]:
        kind = tok[0]
        if kind == "syl":
            _, who, onset, vowel, dur, m0, m1 = tok
            sig.extend(_syllable(rng, bases[who], onset, vowel, dur, m0, m1))
        elif kind == "pause":
            sig.extend(_gap(tok[1]))
        elif kind == "breath":
            sig.extend(_breath(rng, tok[1]))
        else:
            raise ValueError("token desconhecido: %r" % (tok,))
    return sig


def _room_tone(rng, n):
    """Ruído de sala, grave, muito baixo: a 'distância' da conversa ouvida."""
    nb = bs.blocks(n)
    return bs.biquad(bs.pink(rng, n), "lp", bs.const(1200.0, nb), 0.707)


def _tape_hiss(rng, n):
    """Chiado leve de fita: ruído na faixa do aparelho."""
    nb = bs.blocks(n)
    return bs.biquad(bs.white(rng, n), "bp", bs.const(2600.0, nb), 0.6)


def _band_limit(x, hp_hz, lp_hz, stages=2):
    """Corte de banda: `stages` estágios passa-alta e passa-baixa (2 = 4ª ordem, banda de telefone)."""
    nb = bs.blocks(len(x))
    y = x
    for _ in range(stages):
        y = bs.biquad(y, "hp", bs.const(hp_hz, nb), 0.707)
    for _ in range(stages):
        y = bs.biquad(y, "lp", bs.const(lp_hz, nb), 0.707)
    return y


def build_clip(clip):
    """Sintetiza um clip. Retorna os floats já normalizados (RMS da classe, pico <= teto)."""
    rng = bs.Rng(seed_for(clip["name"]))
    voice = _render_tokens(rng, clip)
    n = len(voice)
    nb = bs.blocks(n)
    voice = bs.unit(voice)
    if clip["setting"] == "device":
        # O chiado da fita sai pelo mesmo alto-falante estreito: entra antes do corte de banda.
        hiss = bs.unit(_tape_hiss(rng, n))
        k_hiss = 10.0 ** (TAPE_HISS_REL_DB / 20.0)
        mixed = [voice[i] + k_hiss * hiss[i] for i in range(n)]
        y = _band_limit(mixed, clip["hp_hz"], clip["lp_hz"])
        target = ONE_SHOT_RMS_DBFS + DEVICE_OFFSET_DB
    else:
        y = _band_limit(voice, clip["hp_hz"], clip["lp_hz"], stages=1)
        room = bs.unit(_room_tone(rng, n))
        k_room = 10.0 ** (ROOM_TONE_REL_DB / 20.0)
        y = [y[i] + k_room * room[i] for i in range(n)]
        target = ONE_SHOT_RMS_DBFS
    y = ws.dc_block(bs.fade_edges(y, 0.005, 0.020))
    return ws._rms_to(y, target), target


def band_spectrum(ints, n_fft=BAND_FFT):
    """Espectro de potência médio (Welch, Hann, 50 % de sobreposição) por bin. Pura Python."""
    x = [v / 32768.0 for v in ints]
    hop = n_fft // 2
    win = [0.5 - 0.5 * math.cos(2.0 * math.pi * i / n_fft) for i in range(n_fft)]
    half = n_fft // 2
    power = [0.0] * (half + 1)
    for start in range(0, max(1, len(x) - n_fft + 1), hop):
        frame = [complex(x[start + i] * win[i], 0.0) for i in range(n_fft)]
        _fft(frame)
        for k in range(half + 1):
            power[k] += abs(frame[k]) ** 2
    return power


def band_edges(ints, n_fft=BAND_FFT):
    """Registro de frequência do clip: menor e maior frequência cuja potência média fica a até
    BAND_EDGE_DB do pico do espectro. Retorna (lo_hz, hi_hz, p05_hz, p95_hz); p05/p95 são a faixa que contém
    90 % da potência (informativo)."""
    power = band_spectrum(ints, n_fft)
    half = n_fft // 2
    peak = max(power[1:])
    if peak <= 0.0:
        return 0.0, 0.0, 0.0, 0.0
    floor = peak * (10.0 ** (BAND_EDGE_DB / 10.0))
    bins = [k for k in range(1, half + 1) if power[k] >= floor]
    lo = bins[0] * SR / float(n_fft)
    hi = bins[-1] * SR / float(n_fft)
    total = sum(power[1:])
    cum = 0.0
    p05 = p95 = None
    for k in range(1, half + 1):
        cum += power[k]
        if p05 is None and cum >= 0.05 * total:
            p05 = k * SR / float(n_fft)
        if p95 is None and cum >= 0.95 * total:
            p95 = k * SR / float(n_fft)
            break
    return round(lo, 1), round(hi, 1), round(p05, 1), round(p95, 1)


def _fft(a):
    """FFT radix-2 iterativa, in place (len(a) potência de 2)."""
    n = len(a)
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            a[i], a[j] = a[j], a[i]
    length = 2
    while length <= n:
        ang = -2.0 * math.pi / length
        wl = complex(math.cos(ang), math.sin(ang))
        half = length // 2
        for i in range(0, n, length):
            w = 1.0 + 0.0j
            for k in range(half):
                u = a[i + k]
                v = a[i + k + half] * w
                a[i + k] = u + v
                a[i + k + half] = u - v
                w *= wl
        length <<= 1
    return a


def generate(out_dir, verbose=True):
    """Gera os três WAV e o manifest.json em out_dir. Retorna o manifesto (dict)."""
    os.makedirs(out_dir, exist_ok=True)
    files = []
    for clip in CLIPS:
        raw, target = build_clip(clip)
        ints = bs.to_int16(raw)
        fname = clip["name"] + "_v1.wav"
        path = os.path.join(out_dir, fname)
        bs.write_wav(path, ints)
        rms_db, peak_db = bs.measure(ints)
        lo, hi, p05, p95 = band_edges(ints)
        n = len(ints)
        device = clip["setting"] == "device"
        files.append(dict(
            file=fname,
            sound_id=clip["name"],
            clue_id=clip["clue_id"],
            role="voice",
            variation=1,
            provisional=True,
            setting=clip["setting"],
            playback=("device_3d" if device else "world_3d"),
            speakers=clip["speaker_list"],
            subtitle_key=clip["subtitle_key"],
            emission_proposal_db=EMISSION_PROPOSAL_DB[clip["seed_tag"]],
            band_hp_hz=clip["hp_hz"],
            band_lp_hz=clip["lp_hz"],
            band_lo_hz=lo,
            band_hi_hz=hi,
            band_width_hz=round(hi - lo, 1),
            band_p05_hz=p05,
            band_p95_hz=p95,
            target_rms_dbfs=target,
            duration_s=round(n / float(SR), 6),
            samples=n,
            rms_dbfs=rms_db,
            peak_dbfs=peak_db,
            sha256=None,
        ))
        if verbose:
            print("%-32s %-10s %6.3f s  RMS %7.2f  pico %7.2f  registro %6.1f-%6.1f Hz" % (
                fname, clip["setting"], n / float(SR), rms_db, peak_db, lo, hi))
    # sha256 depois de gravar todos (a ordem dos arquivos não muda nenhum byte)
    for entry in files:
        entry["sha256"] = sha256_file(os.path.join(out_dir, entry["file"]))
    manifest = dict(
        generator="tools/audio/clue_voices_synth.py",
        generator_version=GENERATOR_VERSION,
        seed_base=SEED_BASE,
        sample_rate=SR,
        bit_depth=16,
        channels=1,
        normalization=dict(
            one_shot_rms_dbfs=ONE_SHOT_RMS_DBFS,
            device_offset_db=DEVICE_OFFSET_DB,
            peak_ceiling_dbfs=PEAK_CEILING_DBFS,
            room_tone_rel_db=ROOM_TONE_REL_DB,
            tape_hiss_rel_db=TAPE_HISS_REL_DB,
            measure="RMS da clip inteira; pico sobre as amostras int16 (divisor 32768); registro = faixa "
                    "com potência média (Welch, Hann, 1024, 50 %) a até 30 dB do pico; p05/p95 informativos",
        ),
        emission=dict(
            status="proposta, ainda não ligada ao jogo",
            category="VOICE",
            reference="content/data/acoustics/noise_levels.tres (voice_talk_db = 55, voice_shout_db = 75)",
            proposal_db=dict(c1_01=EMISSION_PROPOSAL_DB["c1_01"], c1_03=EMISSION_PROPOSAL_DB["c1_03"],
                             c1_04=EMISSION_PROPOSAL_DB["c1_04"]),
        ),
        provisional=dict(
            roles=["voice"],
            sound_ids=[c["name"] for c in CLIPS],
            note=("F5-007b (D5-10): vozes das pistas do capítulo 1, sintetizadas, PROVISÓRIAS. Murmúrio "
                  "ininteligível no registro de cada falante; a fala completa está na legenda (clue.c1_0x em "
                  "subtitles_pt_br.json). Troca por gravação com o mesmo nome e o mesmo manifesto."),
        ),
        files=files,
    )
    text = json.dumps(manifest, indent=2, sort_keys=True, ensure_ascii=True) + "\n"
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="ascii", newline="\n") as f:
        f.write(text)
    return manifest


def main(argv=None):
    ap = argparse.ArgumentParser(description="Gera as vozes provisórias das pistas do capítulo 1 (F5-007b).")
    ap.add_argument("--out", default=DEFAULT_OUT, help="pasta de saída (padrão: game/content/audio/voice_clues)")
    ap.add_argument("--quiet", action="store_true")
    ap.add_argument("--patch-imports", action="store_true",
                    help="ajusta os .wav.import da pasta (PCM) e sai")
    args = ap.parse_args(argv)
    out_dir = os.path.abspath(args.out)
    if args.patch_imports:
        print("imports ajustados: %d" % ws.patch_imports(out_dir))
        return 0
    manifest = generate(out_dir, verbose=not args.quiet)
    total = sum(f["samples"] for f in manifest["files"]) * 2
    print("arquivos: %d | bytes de audio: %d (%.3f MB)" % (len(manifest["files"]), total, total / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())
