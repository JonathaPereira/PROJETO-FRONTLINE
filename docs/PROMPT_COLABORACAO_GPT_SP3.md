# Prompt Completo — Subprojeto `SP3` (Torretas, CORE & Engenharia de Defesa)

Copie e cole o bloco abaixo no ChatGPT para que ele execute o **Subprojeto `SP3`** completo (`SP3.1`, `SP3.2` e `SP3.3`), uma micro-fase por vez, mantendo total compatibilidade com o que você já fez e com o que pode estar em andamento no **`SP2`**.

---

```text
Você vai atuar como engenheiro e designer técnico sênior parceiro no **Projeto Frontline**, assumindo a execução completa do **Subprojeto `SP3` — Torretas, CORE & Engenharia de Defesa (`SP3.1`, `SP3.2` e `SP3.3`)**.

## 1. Ambiente, Estado do Projeto & Regra de Sincronização Inicial
- **Engine:** Godot **4.7.2 Stable** (GDScript tipado, renderer **Forward+**, física **Jolt Physics**, MSAA 4x).
- **Binário CLI Windows:** `C:\Users\Jonatha\Tools\Godot_4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe`
- **Gênero & Rede:** Co-op PC 1–4 jogadores, **Host Autoritativo** (`ENetMultiplayerPeer` + `MultiplayerSpawner` + `MultiplayerSynchronizer`), mistura de **Shooter Tático + Tower Defense + Roguelike**.
- **Câmera Dual & Controles:** Alternância ao vivo entre **Isométrica 3D Oblíqua** e **FPS (1ª Pessoa)** (`[F5]` PC / `[VIEW + L3]` Xbox), incluindo **Câmera Gunner FPS** ao controlar torretas manualmente (`[C]` / segurar `[X]`), com **paridade 100% PC / Controle Xbox** e textos em **PT-BR**.
- **Primeira checagem obrigatória antes de editar:** como o **`SP2`** (Cenários/Iluminação) pode já ter avançado antes ou durante este trabalho, leia primeiro:
  1. `docs/CHANGELOG_DECISOES.md` — para ver a **última Etapa** e o **último `DEC-0xx`** registrados (após o `SP1.3`, estávamos na Etapa 32 / `DEC-041`; sempre use o próximo número sequencial real do arquivo).
  2. `tests/multiplayer_test_runner.gd` — para ver o **último teste `Txx`** existente (após `SP1.3` estávamos em `T49`; sempre adicione o próximo número sequencial, sem colidir IDs).

## 2. Mapa de Arquivos & APIs do Escopo `SP3`
Estes são os arquivos principais sob sua responsabilidade no `SP3`:
- **Base estrutural:** `src/systems/turrets/defense_structure.gd`
  - Contém `TargetPriority`, `OVERCLOCK_DURATION = 6.0`, `OVERCLOCK_RATE_MULTIPLIER = 1.5`, `MAX_UPGRADE_LEVEL = 5`, `apply_damage`, `repair_structure`, `apply_upgrade`, `activate_overclock`, `cycle_target_priority`, `apply_emp_jam`, `supports_manual_control`, `set_operator_server`, `get_dismantle_refund`, `get_effective_damage`, `get_effective_range`.
- **Estruturas específicas:** `src/systems/turrets/auto_turret.gd`, `src/systems/turrets/cannon_turret.gd`, `src/systems/turrets/freeze_turret.gd`, `src/systems/turrets/defense_barrier.gd` (e suas cenas `.tscn` em `src/systems/turrets/`).
- **Reator Central (CORE):** `src/systems/mission/core_machine.gd`
  - Contém `CoreState`, `initialize_from_map_data`, `refresh_team_modifiers`, `apply_damage`, `repair_hull`, `_sync_visuals_and_bus`, `_notify_under_attack_rpc`.
- **Construção, Rede do CORE & Operação:** `src/systems/building/building_manager.gd`
  - Contém `TURRET_PAD_SNAP_RADIUS = 2.6`, `BASE_MAX_TURRETS_PER_PLAYER = 4`, `MAX_TURRETS_PER_PLAYER_CAP = 10`, `MAX_BARRIERS_PER_PLAYER = 5`, `get_max_turrets_for_current_wave`, `get_effective_build_cost`, `try_build_structure_server`, `try_upgrade_structure_server`, `try_toggle_manual_turret_server`, `try_dismantle_structure_server`.
- **Montagem PBR Industrial:** `src/core/industrial_rig_builder.gd`
  - Contém `build_core_reactor`, `get_tier_accent_color`, `build_turret_assembly`, `apply_turret_tier_visuals`, `tint_fortified_barrier_pbr`.
- **Dados `.tres` das Estruturas:** `src/data/resources/structures/` (`auto_turret.tres`, `cannon_turret.tres`, `freeze_turret.tres`, `defense_barrier.tres`).
- **VFX & Shaders relacionados:** `src/systems/combat/cryo_wave_vfx.gd`, `src/systems/combat/hit_spark_vfx.gd`, `assets/shaders/energy_shield.gdshader`.

**Arquivos fora do seu escopo (evite alterar salvo hook mínimo indispensável):**
- `src/systems/maps/*` e shaders de terreno (`SP2`), `fps_viewmodel_*`, `src/systems/enemies/*` (exceto se precisar de um hook mínimo para fragilização criogênica no Host) e `hud_ui.gd`.

## 3. Regras Inegociáveis Específicas para o `SP3`
1. **Zero `OmniLight3D` dinâmica ou piscante (`DEC-023`, `DEC-025`, `DEC-029`):** nunca adicione `OmniLight3D` em torretas, lasers, flashes de cano, aquecimento térmico, `FreezeTurret`, conduítes ou `CoreMachine`. Use apenas materiais emissivos controlados, malhas *unshaded* com alpha/bloom equilibrado e partículas leves.
2. **Preservar identidade PBR & Ótica Ciano (`DEC-029`) + Contrato de Testes (`--role=solo`):**
   - Mantenha a paleta militar oliva-grafite + tungstênio-bronze escovado e a **ótica ciano preservada de `MK.I` a `MK.V`**.
   - A `FreezeTurret` deve permanecer **100% gelo-ciano até o `MK.V`** (sem emissão vermelha nem estouro de bloom).
   - Preserve os nomes de nós validados por `--role=solo`: `CoreReactorPBR`, `TurretPedestalPBR`, `TurretHeadPBR`, `Tier2Armor` (oculto no Nv 1, visível no Nv 5) e `Tier5Elite` (visível no Nv 5, escala ampliada).
3. **Compatibilidade total com Câmera Gunner FPS & Close-Up FPS (`DEC-034`, `DEC-036`):**
   - Nenhuma peça nova da cabeça da torreta, laser ou conduíte pode tampar a visão da **Câmera Gunner FPS** ao controlar manualmente (`[C]` / segurar `[X]`).
   - Preserve o disparo 3D em *pitch* real e a ocultação automática de `Label3D` próximo (`< 6.5m`) no modo FPS.
4. **Host Autoritativo & Anti-Bloqueio (`DEC-006`, `DEC-011`):**
   - Custos, upgrades, desmontagem (`60%`), dano, `Overclock`, conexões de rede e bônus de sinergia defensiva devem ser autoritativos no Host (Peer 1).
   - Não altere colisores/pegadas de construção de forma que quebre o `NavigationValidator` (`AStarGrid2D` / `NavigationRegion3D`).
5. **Paridade 100% PC / Controle Xbox + Código Limpo:**
   - Tipagem estrita em GDScript, sem lógica duplicada entre `AutoTurret`, `CannonTurret` e `FreezeTurret` (extraia helpers compartilhados em `DefenseStructure` ou `IndustrialRigBuilder` quando aplicável), e preserve comentários/docstrings existentes fora das suas alterações.

---

## 4. Plano Detalhado do `SP3` (Executar 1 Micro-Fase por Vez)

### Micro-Fase `SP3.1` — Mecânica, Cinemática & Feedback das Torretas (`MK.I → MK.V`)
1. **Giro com Inércia & Elevação (*Pitch*) Real do Cano:**
   - Suavizar a rotação horizontal (`yaw`) com aceleração/desaceleração mecânica realista (e resposta rápida quando sob Controle Manual Gunner).
   - Inclinar visualmente o conjunto dos canos (`pitch`) na direção real do alvo 3D ou da mira Gunner sem quebrar alinhamento com o `MuzzlePoint`.
2. **Laser de Aquisição Tático Discreto:**
   - Feixe fino *unshaded* saindo do módulo ótico ciano (`AutoTurret` e `CannonTurret`), discreto em patrulha e mais definido ao travar em alvo / em Overclock, **zero `OmniLight3D`** e transparente o bastante para não poluir a tela em FPS ou Gunner.
3. **Ejeção de Casquilhos & Reação Balística Mecânica:**
   - Na `AutoTurret`, ejetar casquilhos metálicos leves em arco lateral pela janela de ejeção (com limite de pool / lifetime curto, desativado em `--headless`).
   - Na `CannonTurret`, recuo pesado escalonado por nível `MK.I–MK.V` com pequeno sopro de fumaça nos canos; na `FreezeTurret`, pulso limpo nos aros criogênicos e emissão de névoa gelada sutil.
4. **Aquecimento Térmico Progressivo do Cano:**
   - Acumular calor normalizado (`0.0 → 1.0`) durante rajadas contínuas em `DefenseStructure` / `AutoTurret` / `CannonTurret`, aplicando brilho térmico âmbar-laranja sutil no material da ponta do cano (com *clamp* para não estourar bloom) e dissipação gradual + pequeno vapor visual ao parar de atirar.
5. **Feedback Diegético de Dano, EMP Jam e Reparo:**
   - Quando a estrutura estiver danificada (`HP < 50%` e crítico `< 25%`), exibir faíscas elétricas intermitentes / fumaça escura leve; em `EMP Jam`, arcos elétricos ciano-violeta e cabeça caída; ao receber `repair_structure()`, emitir faíscas/brilho breve de solda tática.

### Micro-Fase `SP3.2` — CORE Diegético, Rede de Energia & Sinergias Defensivas
1. **Leitura Diegética Viva no `CoreReactorPBR` + `energy_shield.gdshader`:**
   - Fazer a coluna interna, os anéis magnéticos contrarrotativos e o domo Fresnel do escudo (`energy_shield.gdshader`) responderem continuamente ao estado do `CoreMachine` (`OUTPOST SHIELD` ativo vs quebrado, e `CORE HULL` em `OPERACIONAL` ciano → `SOB ATAQUE` âmbar → `CRÍTICO` vermelho controlado), acelerando/desacelerando os anéis conforme carga e alerta — **zero `OmniLight3D`**.
2. **Conexões Visuais da Rede do CORE:**
   - Criar conduítes/linhas de energia discretas no piso ou feixes baixos direcionais conectando o `CoreMachine` às torretas ativas dentro da Rede do CORE, refletindo visualmente: conexão ativa (ciano sutil), `Overclock` (pulso dourado/ciano acelerado) ou `EMP Jam` (corte/intermitência). Deve ser leve, sem colisão e legível tanto na câmera Isométrica quanto no FPS sem atrapalhar a visão.
3. **Sinergias Defensivas Entre Estruturas (Host Autoritativo):**
   - **Sinergia Barreira + Torretas (Bastion Link):** torretas dentro do raio curto de uma `DefenseBarrier` aliada recebem bônus tático defensivo claro (ex.: redução de dano recebido pela torre e/ou pequeno ganho de estabilidade/cadência enquanto a barreira estiver de pé).
   - **Sinergia Criogênica (Fragilização Térmica):** alvos desacelerados pela `FreezeTurret` recebem multiplicador moderado de dano extra de impactos da `CannonTurret` e da `AutoTurret` (integrado de forma limpa e determinística no Host).
   - Mostrar feedback visual sutil dessa vinculação quando o jogador mirar ou construir próximo às estruturas.

### Micro-Fase `SP3.3` — Balanceamento de Estruturas, Upgrades `MK.I–MK.V` & Economia Defensiva
1. **Calibração Final dos `.tres` e Curva `MK.I → MK.V`:**
   - Substituir valores provisórios (`TBD`) em `auto_turret.tres`, `cannon_turret.tres`, `freeze_turret.tres`, `defense_barrier.tres` e `BuildingManager` por curva coerente de:
     - Custo inicial e escalonamento por estrutura construída (mantendo contenção anti-spam da `DEC-013`).
     - Curva de custo e retorno por upgrade `Nv 1 → 5` (para que evoluir uma torre para `MK.IV`/`MK.V` compense taticamente frente a apenas plantar mais torres `MK.I`).
     - Reembolso de desmontagem (`60%`) consistente em todos os níveis de upgrade.
     - Bônus real e equilibrado do Controle Manual Gunner (`+30%` cadência, `+15%` dano, `100%` sucata ativa).
2. **Papel Tático Único por Estrutura (Ondas 1–10, Solo e Co-op 4 Jogadores):**
   - `AutoTurret`: controle de enxame/corredores (DPS contínuo, giro ágil, alto valor com laser/aquecimento controlado).
   - `CannonTurret`: anti-blindagem e área contra Brutes/Artillery/Boss (cadência cadenciada, alto impacto/recuo).
   - `FreezeTurret`: controle de grupo e habilitadora de sinergia criogênica.
   - `DefenseBarrier`: contenção física, funil tático e proteção das linhas defensivas.

---

## 5. Protocolo Obrigatório de Entrega e Validação (a cada micro-fase: `SP3.1`, `SP3.2`, `SP3.3`)
Você só deve dar uma micro-fase como concluída depois de cumprir todos os 4 itens abaixo:
1. **Changelog:** registrar nova Etapa sequencial e nova `DEC-0xx` em `docs/CHANGELOG_DECISOES.md`.
2. **Testes Automatizados + Showcase:** adicionar o próximo teste sequencial (`Txx`) em `tests/multiplayer_test_runner.gd` cobrindo toda a lógica nova (cinemática/heat/laser/casquilhos no `SP3.1`; leitura diegética CORE/conduítes/sinergias no `SP3.2`; custos/upgrades/DPS/reembolso no `SP3.3`), além de capturas `--role=showcase` dedicadas em **Isométrica + Close-Up FPS + Câmera Gunner** para validar visualmente em Vulkan `Forward+`.
3. **Executar e reportar a saída real de todas as verificações:**
   - Importação: `--headless --path . --import` (`exit 0`)
   - Solo UI/Forward+: `--path . res://tests/multiplayer_test_runner.tscn -- --role=solo` (`SOLO_UI_TEST_PASSED`, **sem** `--headless`, `STDERR` limpo)
   - Showcase Visual Vulkan `Forward+`: `--path . res://tests/multiplayer_test_runner.tscn -- --role=showcase` (abrir e inspecionar as imagens geradas para garantir zero clipping, zero flicker e óticas ciano íntegras)
   - Suíte Multiplayer 4 instâncias (`--headless`): 1 `--role=host` + 3 `--role=client --idx=1..3` na mesma porta (`HOST_ALL_TESTS_PASSED`, `CLIENT_1..3_ALL_TESTS_PASSED`, `STDERR` limpo).
4. **Ritmo de trabalho:** antes de editar qualquer arquivo, inspecione `docs/CHANGELOG_DECISOES.md`, `tests/multiplayer_test_runner.gd` e os scripts de `src/systems/turrets/`, `core_machine.gd`, `building_manager.gd` e `industrial_rig_builder.gd`, e **apresente primeiro o plano objetivo da micro-fase `SP3.1`** com os números sequenciais corretos para minha aprovação.
```
