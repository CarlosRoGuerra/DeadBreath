# Audio Design — DEAD BREATH

| Campo | Valor |
|---|---|
| Versão | 1.0 (F3-012, 2026-11-21) |
| Estado | **Validado por testes**: revisão F3-010 e validação F3-011 (APROVADO COM RESSALVAS). **O som final ainda não foi ouvido pelo usuário** (BUG-013, GAME-006, GAME-009) |
| Código | `game/presentation/audio/` (BreathingAudio, NoiseAudioRouter, RainAmbience, WorldClips, NoiseGain); `game/presentation/ui/subtitles.gd`; `game/default_bus_layout.tres` |
| Conteúdo | `game/content/audio/body/` (41 WAV) e `game/content/audio/world/` (98 WAV), cada um com `manifest.json`; `game/content/data/subtitles/subtitles_pt_br.json` |
| Ferramentas | `tools/audio/body_synth.py`, `world_synth.py`, `check_regen.py`, `audition.ps1` |
| Fontes | DATA_STRUCTURES §2.1–§2.4; COMPONENT_CONTRACTS §6.5, §6.6 e §14 |

## 1. Princípios

1. **O que o jogador ouve é o que a IA calcula.** O volume de todo som vem do nível percebido (`PropagationResult.perceived_db`) no ouvido do jogador, nunca da distância ao emissor. A atenuação nativa do Godot fica desligada (NOI-INV-2). Se o jogador ouve a própria respiração alta, um inimigo perto também ouve.
2. **Nenhum som sem evento.** Respiração, chiado e tosse do jogador nascem num único produtor, o BreathEmitter. O áudio só toca o que passou pelo AcousticWorld (NOI-05).
3. **O corpo fica dentro da cabeça.** Os sons do corpo do jogador não têm posição 3D. Os do mundo são 3D, só com panning.
4. **Procedural e determinístico.** Os 139 arquivos foram sintetizados por geradores com semente fixa e conferidos bit a bit (`check_regen.py`). Se a escuta reprovar, troca-se por gravação ou CC0 (`ASSET_LICENSES.md`).

## 2. Cadeias

| Cadeia | Produtor | Caminho | Quem toca |
|---|---|---|---|
| Corpo do jogador | BreathEmitter (respiração, chiado, tosse, gasp, bombinha) | AcousticWorld → `noise_resolved_for_player` | BreathingAudio (sem posição) |
| Mundo | NoiseEmitter (portas, objetos, passos e queda do jogador) | AcousticWorld → `noise_resolved_for_player` | NoiseAudioRouter (3D) |
| Ambiente | estado do clima do AcousticWorld (piso da sala, `thunder_started`) | — | RainAmbience |

O router ignora o corpo do jogador e o BreathingAudio ignora o mundo; os dois sentidos têm teste. Passos e portas do próprio jogador são sons do mundo.

## 3. Regra de ganho (NoiseGain)

```
até 45 dB percebidos:  ganho = max(percebido − 45, −45)      (1:1)
acima de 45 dB:         ganho = min((percebido − 45)/4, +6)   (4:1 até o teto, em 69 dB)
```

| Percebido (dB) | 20 | 30 | 40 | 45 | 50 | 60 | 65 | ≥ 69 |
|---|---|---|---|---|---|---|---|---|
| Ganho (dB) | −25 | −15 | −5 | 0 | +1,25 | +3,75 | +5 | +6 |

- A mesma regra serve ao corpo e ao mundo: no mesmo nível percebido, os dois soam igual.
- A regra antiga saturava em 0 dB acima de 45, e porta normal, corrida, tosse e porta batida soavam iguais. A compressão mantém a ordem até 69 dB; acima disso, o timbre do arquivo diferencia.
- Os clips têm RMS de referência de −24 dBFS e picos entre −10 e −4 dBFS.
- O Master tem um `AudioEffectHardLimiter` com teto de −1 dBFS. Sons altos sobrepostos dependem dele (GAME-009): conferir na escuta.
- **Troca consciente:** acima de 45 dB, a diferença de nível percebido chega comprimida ao volume. Por exemplo, a porta batida atrás de uma porta fechada perde 15 dB no ouvido e 3,75 dB no volume. A decisão entre audível e inaudível acontece na faixa 1:1, abaixo de 45 dB; acima, a compressão preserva a ordem sem clipar. Os números exatos aparecem na visão de debug (F5).

## 4. Biblioteca e escolha de arquivo

| Família | Arquivos | Variações |
|---|---|---|
| Corpo: respiração calma, rápida, ofegante (inspira e expira); chiado; tosse; aviso de tosse; gasp; bombinha | 41 | 3 a 8 por som |
| Passos: madeira, tapete, azulejo, concreto × rastejar, agachado, devagar, andando, corrida | 60 | 3 |
| Portas: lenta, normal, batida, trancada | 12 | 3 |
| Impactos leve, médio, pesado; queda; arrasto de móvel | 15 | 3 |
| Chuva: interna, janela, exterior (loops) | 3 | 1 |
| Trovão: ronco e estalo | 8 | 4 |

**Escolha** (NoiseAudioRouter):
- **Passos:** `sound_id = footstep_<superfície>`. A marcha sai da intensidade menos o modificador da superfície, com fronteiras no ponto médio entre os níveis vizinhos. Contrato: quem emite passos usa `NoiseLevels.footstep_level` sem outro modificador.
- **Impacto:** abaixo de 60 dB leve, até 70 médio, acima pesado.
- **Variação e pitch:** sorteia sem repetir a variação anterior; pitch ±4 %.
- **Vozes:** no máximo 12 simultâneas; a mais antiga sai.

**Corpo** (BreathingAudio): inspiração e expiração encadeadas pelo período respiratório. `pitch = clamp(nominal/período; 0,87; 1,15)`; o que sobra é silêncio, e a expiração nunca é cortada. O chiado é uma camada.

## 5. Espaço e reverb

- **Posição da voz 3D:** o ponto de entrada do caminho. No caminho direto é a fonte. Por um portal, é o portal por onde o som entra na sala do ouvinte, então a direção percebida é a da passagem.
- **Reverb:** o barramento da sala de quem ouve (`RoomVolume.reverb_bus`).

| Barramento | Uso | Reverb |
|---|---|---|
| `reverb_small` | cômodos | room_size 0,25, wet 0,2 |
| `reverb_large` | corredor, hall | room_size 0,75, wet 0,35 |
| Master | exterior, sem sala | limitador −1 dBFS |

## 6. Chuva e trovão

- **Camada pelo piso da sala do ouvinte:** abaixo de 25 dB interna, de 25 a 33 janela, a partir de 33 exterior.
- A troca de camada é um crossfade de potência constante de 2 s.
- **Nível:** a saída de qualquer camada fica em `piso − 69 dBFS`, a mesma escala de um passo com o mesmo nível percebido. O que a IA usa como mascaramento é o que o jogador ouve.
- **Trovão:**
  - no `thunder_started`, toca o ronco (sempre) e o estalo (50 %);
  - o nível é o limiar que ele impõe (piso + 20 dB) pela regra de ganho: porão −13 dB, cômodo interno −3 dB, janela +0,75 dB, exterior +3,25 dB;
  - fica desligado por padrão; o nível liga (`AcousticWorld.thunder_enabled`) e o intervalo é de 60 a 180 s.

## 7. Legendas (ACC-04)

- **O que gera legenda** (AcousticWorld):
  - a tosse (não o aviso), as portas e as falas, sempre que audíveis;
  - passos ou corrida de outra fonte, só a partir do limiar + 10 dB;
  - o barulho do próprio jogador, nunca.
- **Repetição e duração:** o mesmo som não repete antes de 2 s; duração mínima de 1,5 s.
- **UI `Subtitles`:** até 3 linhas na base da tela, com tamanho (`subtitles_size`, de 0,75 a 2) e liga/desliga (`subtitles_enabled`) aplicados na hora.
- **Textos:** tabela pt-BR em `subtitles_pt_br.json`, entre colchetes ("[tosse]", "[porta]", "[porta rangendo]", "[passos próximos]"). Chave sem texto não aparece e gera um aviso.

## 8. Testes

| Critério | Arquivos |
|---|---|
| NOI-04 (paridade áudio × IA, 20 eventos, ≤ 0,5 dB) | `tests/integration/audio/test_noise_audio_router.gd` |
| NOI-05 (produtor único) | `tests/integration/audio/`, `tests/property/qa/test_f2011_audio_corpo.gd`, `tests/integration/acoustics/test_noise_emitter_corpo.gd` |
| Regra de ganho, chuva e trovão | `tests/unit/audio/test_noise_selection.gd`, `tests/integration/audio/test_rain_ambience.gd`, `test_bus_layout.gd` |
| Integração na cena jogável | `tests/integration/world/test_playable_world_audio.gd` |
| Legendas (ACC-04) | `tests/unit/ui/`, `tests/integration/ui/` |
| Picos e regeneração | `tests/property/audio/`, `python tools/audio/check_regen.py --set world` |

## 9. Pendências

- **Escuta pelo usuário:** `tools\audio\audition.ps1` (corpo) e `tools\audio\audition.ps1 -Set world` (mundo). Decide BUG-013 (som do corpo), GAME-006 (sobreposição do chiado) e GAME-009 (limitador).
- **F4:** música adaptativa, falas dos inimigos (VOICE) e sons corporais de inimigos no router (GAME-010).
- **F5-007b:** o ClueVoicePlayer (§10) ainda não está nos pontos das pistas (Level Designer, F5-007a); a escuta das três vozes é do usuário.

## 10. Vozes das pistas do capítulo 1 (F5-007b, provisórias)

Decisão D5-10 (usuário, 2026-12-01): as conversas ouvidas (CLUE-C1-01 e C1-04) e a mensagem da secretária (C1-03) usam murmúrio procedural ininteligível no registro de cada falante, com a fala completa na legenda. As vozes reais entram depois, sem mudança de código: os ids de som e as chaves de legenda ficam estáveis.

| `sound_id` | Pista | Falante(s) | Cena | Registro medido (-30 dB do pico) | Duração | Classe | Emissão proposta | Legenda |
|---|---|---|---|---|---|---|---|---|
| `voice_clue_c1_01_intruders` | CLUE-C1-01 | Vitor (118 Hz) e Nando (165 Hz), alternando | conversa ouvida na sala | 43 a 4 393 Hz | 5,33 s | conversa (RMS −24 dBFS) | 55 dB | `clue.c1_01` |
| `voice_clue_c1_03_bianca` | CLUE-C1-03 | Bianca (212 Hz) | secretária eletrônica, aparelho na sala | 172 a 3 618 Hz | 3,72 s | alto-falante pequeno (RMS −32 dBFS) | 45 dB | `clue.c1_03` |
| `voice_clue_c1_04_rocha` | CLUE-C1-04 | Rocha (102 Hz), tom de ordem | conversa ouvida no corredor | 43 a 4 178 Hz | 4,81 s | conversa (RMS −24 dBFS) | 60 dB | `clue.c1_04` |

**Arquivos:** `game/content/audio/voice_clues/` (um WAV por pista, `<sound_id>_v1.wav`, PCM 16 bits, mono, 44,1 kHz, `manifest.json`). Gerador: `tools/audio/clue_voices_synth.py`. Só uma variação por pista: são três vozes, não um conjunto.

**Síntese.** Reusa as primitivas de `world_synth.py` e `body_synth.py`, com três diferenças para fala à distância: a fonte glotal tem 24 harmônicos com amplitude 1/k^0,8 (o Observer usa 9 e 1/k^1,1, que deixa a fala escura demais para medir registro); os formantes F2 e F3 têm peso 0,9 e 0,6; e o ruído de aspiração fica centrado em 2,4 kHz. Cada sílaba tem uma consoante (oclusiva em rajada, fricativa ou nasal) e um núcleo vocal com contorno de altura: a frase cai no fim da afirmação e sobe na pergunta. Prosódia de fala, sem palavras reconhecíveis.

**Secretária.** Banda de telefone em 4ª ordem (passa-alta de 330 Hz e passa-baixa de 2 900 Hz, dois estágios cada). O chiado de fita (−30 dB em relação à voz, centrado em 2,6 kHz) entra antes do corte, porque sai pelo mesmo alto-falante estreito. A classe é −8 dB em relação a uma conversa de mesma classe (`device_offset_db`).

**Medida de registro.** Frequência mais baixa e mais alta cujo espectro médio (Welch, Hann, 1 024 amostras, 50 % de sobreposição) fica até 30 dB abaixo do pico. Com esse critério a secretária tem 79 % da largura da conversa mais larga, e as duas bordas caem (testado em -40 dB também). Os percentis de 5 % e 95 % da potência ficam no manifesto só como informação: com a energia concentrada nos formantes graves, não separam as classes.

**Níveis de emissão (proposta, ainda não ligada).** A escala é a de `content/data/acoustics/noise_levels.tres`. As conversas usam `voice_talk_db` (55 dB), o mesmo nível de uma fala comum. Rocha dá uma ordem, mais firme que uma conversa e abaixo do grito (`voice_shout_db`, 75 dB): proposta de 60 dB, que pede um campo novo (`voice_order_db`) em `sim/acoustics/noise_levels.gd`. A secretária é uma fonte pequena: 45 dB, 10 dB abaixo de uma conversa. O volume de jogo continua vindo do nível percebido (§1), e a classe dos arquivos já traz as diferenças de nível de origem.

**Textos.** A fala completa está em `subtitles_pt_br.json`, uma linha por falante. A NARRATIVE dá as falas entre aspas; não foi preciso redigir conteúdo novo. Só a divisão de CLUE-C1-01 entre Vitor e Nando é escolha de autoria (a NARRATIVE não diz quem fala), e os sinais de pontuação foram acrescentados.

**Reprodução (ClueVoicePlayer, L3, `game/presentation/audio/clue_voice_player.gd`).** Nó 3D na pista, com `clue_sound_id` e `subtitle_key` exportados. Carrega o clipe pelo manifesto de `voice_clues/` (próprio carregador; WorldClips e NoiseAudioRouter não mudam). `play()` toca num AudioStreamPlayer3D filho, sem atenuação nativa, no barramento `bus` (Master por padrão), e pede a legenda ao EventBus (`subtitle_requested`, com duração mínima de 1,5 s). Não repete enquanto toca; emite `finished`. **Áudio só de apresentação** (decisão do Director, GAME-017): não emite NoiseEvent e não passa pelo AcousticWorld, então o Observer não ouve a conversa roteirizada. Os dB propostos acima são o volume relativo de reprodução; o RMS do arquivo já traz a diferença entre conversa e secretária. Id desconhecido: Log.error e nada toca. Testes: `tests/integration/audio/test_clue_voice_player.gd`.

**Caminho para gravação real.** (1) Gravar ou obter CC0 (D-06, com registro em `ASSET_LICENSES.md`) e salvar em `game/content/audio/voice_clues/<sound_id>_v1.wav`, com o mesmo nome; (2) abrir o projeto no Godot (`--import`), depois `python tools/audio/clue_voices_synth.py --patch-imports` e outro `--import`; (3) atualizar no manifesto a duração, o RMS, o pico, o registro e o sha256 do arquivo novo (os testes de manifesto e de sha256 reprovam se não bater); (4) manter a legenda e o id de som. A troca não exige mudança de código.

**Testes:** `tests/integration/audio/test_clue_voices_manifest.gd` (manifesto × disco, sha256, importação, formato, duração ≤ 45 s, pico, registro e emissão da secretária) e `tests/unit/audio/test_clue_subtitles.gd` (chaves, formato `[Falante] texto`, falantes contra o manifesto). Geração bit a bit: `python tools/audio/check_regen.py --set clues`.

**Limitações.** Não foi ouvido pelo autor: a avaliação é objetiva (espectro, duração, níveis). A fala sintética ainda tem a maior parte da energia abaixo de 1 kHz, então o registro absoluto não representa uma voz real; o teste compara só as duas classes entre si. A secretária não tem o bipe de início de mensagem. A legenda `clue.c1_01` tem duas linhas, e a regra de `tests/unit/ui/test_legendas_tabela.gd` (F3-006) ainda não cobre chaves `clue.*` (ver o relatório da F5-007b).
