# Sistema de checkpoint e captura — DEAD BREATH

| Campo | Valor |
|---|---|
| Versão | 0.1 (F5-005b, Software Architect) |
| Atualizado | 2026-12-01 |
| Contratos | COMPONENT_CONTRACTS §12 (checkpoint), §15 (SaveService); DATA_STRUCTURES §6 e §6.1 (D5-02); SYSTEM_ARCHITECTURE §8 e §14 |
| Testes | PER-01 a PER-10 (TEST_PLAN §2.6); ARC-01, ARC-03, ARC-05, ARC-06 |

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
`InventoryComponent` e `ObjectiveManager` (passos próprios, 5 e 6). Pickups entram pelo grupo `pickup` (ver §4).

## 2. Estado gravado (DATA §6)

| Chave | Conteúdo | Origem |
|---|---|---|
| `rng_states` | `physiology`, `weather`, `acoustics`, `ai_<enemy_id>` | `PhysiologyComponent.to_dict().rng_state`, `AcousticWorld.get_rng_states()`, `EnemyController.get_rng_state()` |
| `player` | `position`, `rotation_y`, `stance`, `physiology` (sem o RNG), `breath`, `threat_monitor` | `PlayerRoot` (API pública), `to_dict()` dos componentes |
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
| 7 | Jogador (posição, rotação, fisiologia, respiração, monitor) e mundo (portas, relógio acústico, pickups) | idem | `passo 7/8` |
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
| Postura não é restaurada | `PlayerMotor` não tem setter público de postura (o `_set_stance` é privado). O `CheckpointManager` grava a postura e registra `Log.warn` se diferir | F5-002 (`player_motor.gd`): proposta `set_stance_for_restore(stance)` |
| Props dinâmicos (`Throwable`) não são Saveable | Fora do escopo do passo 7 nesta onda | F6 (`EnvironmentState` e props) |
| Luzes não são Saveable | Não há luz com estado de jogo no nível ainda | Level Designer, com o `EnvironmentState` |
| `environment_state` vazio | DATA §8 é da F6 | F6-002 |
| Nó `CheckpointManager` e `CheckpointTrigger` não estão nos níveis | `content/levels/` é do Level Designer; os testes montam o gerenciador na sandbox_ia | Level Designer (inserir no ch1 e na sandbox) |
| Escolha de UI na recusa | Hoje reinicia o capítulo | F5-007 (oferta de continuar ou reiniciar) |
| Portal do AcousticWorld | Não verificado diretamente (o estado da porta é conferido) | teste de portal na F5-009 |

## 9. Contrato (propostas, não aplicadas)

- Sinal `CheckpointManager.restore_failed(reason: StringName)` (acrescentado nesta versão; não estava em COMPONENT_CONTRACTS §12).
- `CheckpointManager.restore_last() -> bool` (o contrato dizia `void`).
- `DATA_STRUCTURES §6`: incluir `pickup_quantities` e `weather` em `rng_states`, hoje só listados no texto da F5-005a.
- `PlayerMotor.set_stance_for_restore(stance)` (depende da F5-002).
