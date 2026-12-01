# Sistema de checkpoint e captura — DEAD BREATH

| Campo | Valor |
|---|---|
| Versão | 0.2 (F5-005c; 0.1 da F5-005b) |
| Atualizado | 2026-12-01 |
| Contratos | COMPONENT_CONTRACTS §12 (checkpoint), §15 (SaveService); DATA_STRUCTURES §6 e §6.1 (D5-02); SYSTEM_ARCHITECTURE §8 e §14 |
| Testes | PER-01 a PER-10 (TEST_PLAN §2.6); ARC-01, ARC-03, ARC-05, ARC-06 |
| Mudanças da 0.2 | postura restaurada (`PlayerMotor.set_stance_for_restore`); arremessáveis e mão (§4a); luzes documentadas (§4b); PER-07 completo (§6a); lacunas fechadas ou reclassificadas (§8) |

## 1. Visão geral

Um checkpoint é um envelope JSON legível (`user://saves/<capítulo>_checkpoint.json`) com o estado de simulação gravado de
forma exata (base64 de `var_to_bytes`, D5-02). A captura do jogador grava nada: ela restaura o último checkpoint do capítulo
em oito passos, nesta ordem (COMPONENT_CONTRACTS §12; PER-06).

| Peça | Camada | Responsabilidade |
|---|---|---|
| `SnapshotSchema`, `SnapshotOpenResult` | L1 `sim/persistence/` | Envelope, hash SHA-256, versão, engine, tipos nativos |
| `SaveService`, `AtomicFile` | L0 `autoload/`, `core/` | Gravação atômica (`.tmp`, `.bak`) e leitura com cópia de reserva |
| `SaveableRegistry` | L2 `components/persistence/` | Varredura do grupo `saveable` por `persist_id` |
| `CheckpointManager` | L2 `components/persistence/` | Um por nível: `reach`, `restore_last`, passos 4 a 8, pickups |
| `CheckpointTrigger` | L2 `components/persistence/` | Area3D na camada `trigger` que chama `reach` ao entrar o jogador |
| `CaptureScreen` | L3 `presentation/ui/` | Passos 1 a 3 (trava, sequência, transição) e a chamada da restauração |

Saveables do nível: `Door` (grupo `saveable`, `persist_id` = `door_id`), `AcousticWorld` (relógio, clima, trovão),
`Throwable` (arremessáveis, grupo `saveable`, §4a), `InventoryComponent` e `ObjectiveManager` (passos próprios, 5 e 6).
Pickups entram pelo grupo `pickup` (ver §4). Luzes não são Saveable (ver §4b).

## 2. Estado gravado (DATA §6)

| Chave | Conteúdo | Origem |
|---|---|---|
| `rng_states` | `physiology`, `weather`, `acoustics`, `ai_<enemy_id>` | `PhysiologyComponent.to_dict().rng_state`, `AcousticWorld.get_rng_states()`, `EnemyController.get_rng_state()` |
| `player` | `position`, `rotation_y`, `stance`, `physiology` (sem o RNG), `breath` (fase, período, contagem e abafamento), `threat_monitor` (última perseguição vista e sons de inimigo da janela) | `PlayerRoot` (API pública), `PlayerMotor.get_stance` e `set_stance_for_restore`, `to_dict()` dos componentes |
| `inventory` | `save_state()` do `InventoryComponent` | Saveable |
| `objectives` | `save_state()` do `ObjectiveManager` | Saveable |
| `world` | `save_state()` dos demais Saveables, por `persist_id` | `SaveableRegistry.save_all` (exclui inventário e objetivos) |
| `environment_state` | `{}` na F5 | DATA §8 (F6) |
| `consumed_pickups` | `persist_id` dos pickups consumidos | derivado do catálogo |
| `pickup_quantities` | quantidade restante dos pickups presentes | derivado (extensão de DATA §6, ver §4) |
| `enemies_initial_state` | `spawn_position` (posição no checkpoint) e `state` (PATROL) | `EnemyInitialState` |
| `difficulty_metrics` | `captures`, `chapter_time_s` | contador do gerenciador (ver §5) |

O envelope traz `schema_version` 1, `chapter_id`, `checkpoint_id`, `timestamp_utc`, `engine_version`, `payload_encoding`,
`payload_sha256` e `payload`. A leitura usa `bytes_to_var` (nunca objetos), depois de conferir o hash.

## 3. Sequência de captura (oito passos)

| # | Passo | Quem executa | Log (categoria `capture`) |
|---|---|---|---|
| 1 | Entrada travada | `CheckpointManager.begin_capture()` (chamado pela `CaptureScreen`) | `passo 1/8: entrada travada` |
| 2 | Sequência de captura (escurecimento, legenda "Capturado", 1,0 s) | `CaptureScreen` | `passo 2/8` |
| 3 | Transição (tela preta até 2,5 s) | `CaptureScreen` | `passo 3/8` |
| 4 | Snapshot lido e aberto (`open_envelope`) | `CheckpointManager.restore_last()` | `passo 4/8` |
| 5 | Inventário restaurado | idem | `passo 5/8` |
| 6 | Objetivos restaurados | idem | `passo 6/8` |
| 7 | Jogador (posição, rotação, postura, fisiologia, respiração, monitor); mão solta; mundo (portas, relógio acústico, arremessáveis, pickups); mão de volta ao arremessável que estava nela | idem | `passo 7/8` |
| 8 | `reset_to` de cada inimigo, RNG dos inimigos e acústica, entrada liberada | idem | `passo 8/8` |

PER-06 confere a ordem pelo log (`test_captura_ordem.gd`). Depois do passo 8 o mundo volta a rodar e a tela clareia em 0,6 s.

**Pausa (decisão, F5-005b).** O mundo **não pausa** durante a captura. (i) A restauração dos passos 4 a 8 é uma única chamada,
então nenhum tick de física a divide. (ii) O inimigo que capturou fica travado na área de captura até o `reset_to` (GAME-014),
e a entrada do jogador já está travada, então durante os passos 1 a 3 nada se resolve por baixo. (iii) Pausar o mundo faria a
sequência andar por baixo do menu de pausa, o que o BUG-021 (F4-011) proibiu. Por isso a `CaptureScreen` segue
`PROCESS_MODE_PAUSABLE`: a pausa do menu congela a sequência, e o teste de pausa da F4 continua valendo.

**Recusa (SYSTEM_ARCHITECTURE §14).** Snapshot inválido (JSON corrompido sem cópia, versão maior, hash errado, engine com
`major.minor` diferente, base64 inválido, forma errada) não aplica nada: `Log.error`, sinal `restore_failed(reason)`,
`restore_last()` devolve `false`. A `CaptureScreen` então reinicia o capítulo pela `restart_callable`. Sem checkpoint, o
caminho é o mesmo. A escolha de UI (continuar ou reiniciar) é da F5-007.

**Cópia anterior.** Cada gravação move a anterior para `.bak`. Com o principal corrompido, a leitura usa a cópia válida
(`AtomicFile.read_text`), e o teste PER-08 confirma que a posição volta à do checkpoint anterior.

## 4. Pickups

O pickup pego sai do mundo com `queue_free` (como antes; testes de F1 e F5-003 dependem disso). Para o checkpoint:

- `consumed_pickups` lista o que estava consumido no momento da gravação. Na restauração, o que estiver na lista não volta,
  mesmo que tenha sido recriado depois.
- O que foi pego **depois** do checkpoint volta ao mundo: o `CheckpointManager` monta um catálogo (posição, pai, item e
  quantidade de origem) quando o nível abre (`call_deferred`) e respawna a partir da cena `pickup.tscn`.
- Pickups parciais (inventário cheio) guardam a quantidade em `pickup_quantities`.
- Sem duplicação: o inventário volta ao estado do checkpoint junto com o pickup (PER-05, dez ciclos; e o caso
  "pego antes do checkpoint não volta").

### 4a. Arremessáveis (Throwable, F5-005c)

Cada `Throwable` é Saveable (`persist_id` = `throwable_id`). O estado guarda a transform **livre** (a última fora da mão; se o
objeto está na mão no momento do checkpoint, a transform livre anterior), velocidades, repouso, fonte do som e a janela de
"causado pelo jogador". Além disso, `held`: se o objeto estava na mão.

A restauração não duplica o objeto, que fica num lugar só:

1. Antes do mundo, a mão solta o que segura (`PlayerHold.drop_held`). Se não houver espaço para soltar, avisa e o objeto
   continua na mão (o `load_state` do objeto não o move nesse caso).
2. O mundo é carregado: o objeto volta à transform livre gravada, com as velocidades gravadas.
3. Depois do mundo, se o estado gravado diz "na mão", a mão pega o objeto de volta (`PlayerHold.try_pick`). Se a mão estiver
   ocupada, avisa e o objeto fica livre.

Testes: `tests/integration/persistence/test_props_postura.gd` (livre no lugar gravado, na mão de volta sem duplicar, arremessado
depois do checkpoint volta livre).

### 4b. Luzes (F5-005c)

No slice, nenhum script liga ou desliga luz: as `OmniLight3D` e `SpotLight3D` de `ch1_terreo.tscn` são fixas. Não há estado de
luz de jogo para gravar, então as luzes **não são Saveable**. O PER-04 cobre o que muda (portas e arremessáveis). Quando o
jogo tiver luz com estado (por exemplo, interruptor ou lâmpada que apaga num evento), ela entra como Saveable com o `persist_id`
da luz, junto com o `EnvironmentState` da F6.

## 5. Métricas de dificuldade

`difficulty_metrics` (DATA §7) é gravado, mas `captures` **não volta atrás** na restauração: é o histórico da sessão, e
rolar a contagem de capturas para trás tiraria o sinal de dificuldade. `chapter_time_s` idem. O `DifficultyManager` (F6)
decide se isso muda.

## 6. Determinismo da recarga (GAME-013 e GAME-018)

Medidas com o teste `tests/integration/persistence/test_enemy_recarga.gd` (sandbox_ia, Observer em patrulha, jogador parado,
240 quadros por trilha, `--fixed-fps 60`):

| Comparação | Resultado |
|---|---|
| Recarga 1 x recarga 2 (mesmo checkpoint) | **0 de 240 quadros diferem** (exato) |
| Arranque a frio x recarga | 240 de 240 quadros diferem; desvio máximo 0,040 m (ver abaixo) |

A diferença com o arranque a frio é um atraso de dois quadros no início do movimento: a trilha da recarga começa dois
quadros depois da trilha fria, a mesma sequência de posições. Mudanças testadas em `reset_to`:

- orientação e pitch de spawn voltam (`_spawn_basis`, `_eye_spawn_rotation`); sem isso o olho divergia;
- `NavigationAgent3D.target_position` volta ao spawn (descarta o caminho antigo);
- `_map_settled_frames = 0`: o mapa refaz os dois quadros de assentamento. Sem essa linha a diferença aumentou para 3
  quadros e 0,060 m (medido).

**Proposta (não implementada):** a diferença residual vem da primeira consulta de caminho depois do reset, que a malha do
`NavigationServer3D` só responde no quadro seguinte. Para torná-la idêntica, há duas saídas: (a) reconstruir o agente
inteiro no reset (mais custo, mas sem estado residual) ou (b) gravar no checkpoint o tempo de carência do agente e
reproduzi-lo. Recomendo (a) na F6, quando o esquadrão multiplicar os agentes. Até lá, o contrato é: **recargas do mesmo
checkpoint são idênticas entre si**; a relação com o arranque a frio é caracterizada, não garantida.

### 6a. PER-07 completo (F5-005c)

Em `tests/property/persistence/`:

- `test_per07_reproducao.gd`: ponto (a), tosse agendada, com a bombinha em recarga. Passa: campo a campo e continuação exata.
- `test_per07_completo.gd`, ponto (b): cooldown de tosse ativo com a stamina esgotada. A sequência natural não o alcança (a tosse
  e a exaustão não coincidem nela), então o estado é **preparado**: pega-se um quadro com a stamina esgotada, põe-se o cooldown
  de tosse em 3 s e carrega-se com `from_dict`. O teste confere que, no ponto de salvamento, o cooldown está ativo e a stamina
  esgotada, e depois compara a continuação quadro a quadro com a execução contínua a partir do estado preparado.
- `test_per07_completo.gd`, BreathEmitter e PlayerThreatMonitor: ida e volta campo a campo (`to_dict`), e continuação idêntica
  depois da restauração no meio do roteiro (sons de inimigo e de porta alimentam a janela do monitor).

Os dois componentes ganharam o estado que faltava: o BreathEmitter passou a gravar a contagem de ciclos e o abafamento de
esconderijo (sem o abafamento, o nível dos sons do corpo mudaria depois da restauração).

## 7. Precisão e durabilidade (ARCH-001, GAME-001)

- **Precisão (ARCH-001, resolvido por D5-02):** `var_to_bytes` grava floats e inteiros de 64 bits sem perda. O PER-07
  confere o ida e volta campo a campo, e a continuação quadro a quadro.
- **Durabilidade (GAME-001):** o `FileAccess` do Godot 4.7.2 expõe `flush()` (chamada de `fflush`), mas **não há `fsync`**
  (`ClassDB.class_get_method_list("FileAccess")` confere: nenhum método de sincronização de disco). Ou seja, o `AtomicFile`
  não consegue garantir que o `rename` já esteja no disco numa queda de energia. O risco é a perda da última gravação, nunca
  corrupção silenciosa, porque a leitura cai para `.tmp` e `.bak` e o hash recusa o que estiver incompleto.
  **Proposta:** (1) acrescentar `flush()` antes do `close()` em `AtomicFile` (uma linha, `core/`, precisa da aprovação do
  Director); (2) aceitar o risco residual até haver uma extensão nativa aprovada. Uma GDExtension para `FlushFileBuffers`
  exige aprovação explícita (permissão de binários do projeto).

## 8. Lacunas e dependências

| Lacuna | Motivo | Dono |
|---|---|---|
| Postura | **Resolvida na F5-005c**: `PlayerMotor.set_stance_for_restore`, usado no passo 7 | — |
| Props dinâmicos (`Throwable`) | **Resolvida na F5-005c**: Saveable, com a mão (§4a) | — |
| Luzes | **Documentada na F5-005c** (§4b): o slice não tem estado de luz; não são Saveable | F6, com o `EnvironmentState` |
| `HidingComponent` (esconderijo) não é salvo | O abafamento do BreathEmitter é gravado, mas se o jogador está escondido não é. Restaurar um checkpoint dentro de um esconderijo pode deixar o abafamento sem o esconderijo | F5-002 (`hiding`): salvar o esconderijo ocupado, ou proposta de acessor |
| `environment_state` vazio | DATA §8 é da F6 | F6-002 |
| Nó `CheckpointManager` e `CheckpointTrigger` não estão nos níveis | `content/levels/` é do Level Designer; os testes montam o gerenciador na sandbox_ia | Level Designer (inserir no ch1 e na sandbox) |
| Escolha de UI na recusa | Hoje reinicia o capítulo | F5-007 (oferta de continuar ou reiniciar) |
| Portal do AcousticWorld | Não verificado diretamente (o estado da porta é conferido) | teste de portal na F5-009 |

## 9. Contrato (aplicado pelo Director, D5-09)

- `CheckpointManager.restore_last() -> bool` e o sinal `restore_failed(reason)`: em COMPONENT_CONTRACTS §12.
- `pickup_quantities` e `weather` em `rng_states`: em DATA_STRUCTURES §6.
- `PlayerMotor.set_stance_for_restore(stance)`: implementado nesta versão (player_motor.gd, sem alterar a mediação do PlayerRoot).
- Acessores de estado do BreathEmitter (`cycles_emitted` e `muffle_db` em `to_dict`/`from_dict`): implementados nesta versão.
