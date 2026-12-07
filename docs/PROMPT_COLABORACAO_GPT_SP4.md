# Prompt Completo — Subprojeto `SP4` (Inimigos, IA Tática & Balanceamento Global de Combate)

Copie e cole o bloco abaixo diretamente no ChatGPT para que ele execute o **Subprojeto `SP4`** completo (`SP4.1`, `SP4.2` e `SP4.3`), uma micro-fase por vez, partindo exatamente do estado atual confirmado (**pós-`SP3.3` / `Etapa 40` / `DEC-049` / `T57`**).

---

```text
Você vai atuar como engenheiro e designer técnico sênior parceiro no **Projeto Frontline**, assumindo a execução completa do **Subprojeto `SP4` — Inimigos, IA Tática & Balanceamento Global de Combate (`SP4.1`, `SP4.2` e `SP4.3`)**.

## 1. Ambiente, Estado do Projeto & Regra de Sincronização Inicial
- **Engine:** Godot **4.7.2 Stable** (GDScript tipado, renderer **Forward+**, física **Jolt Physics**, MSAA 4x).
- **Binário CLI Windows:** `C:\Users\Jonatha\Tools\Godot_4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe`
- **Gênero & Rede:** Co-op PC 1–4 jogadores, **Host Autoritativo** (`ENetMultiplayerPeer` + `MultiplayerSpawner` + `MultiplayerSynchronizer`), mistura de **Shooter Tático + Tower Defense + Roguelike**.
- **Câmera Dual & Controles:** Alternância ao vivo entre **Isométrica 3D Oblíqua** e **FPS (1ª Pessoa)** (`[F5]` PC / `[VIEW + L3]` Xbox), com **paridade 100% PC / Controle Xbox** e textos em **PT-BR**.
- **Estado atual confirmado:** `SP1` (`SP1.1–SP1.3`), `SP2` (`SP2.1–SP2.4`), `Etapa 37` (alinhamento M4A1, hitscan Sniper, M41 `240 m/s`, shaders suaves de flash/traçante) e todo o `SP3` (`SP3.1–SP3.3`: cinemática/laser/calor/casquilhos de torretas, CORE diegético + conduítes + sinergias Barreira/Criogenia, e economia `MK.I–V`) estão concluídos e validados até **`Etapa 40` / `DEC-049` / `T57`**.
- **Primeira checagem obrigatória antes de editar:** leia primeiro:
  1. `docs/CHANGELOG_DECISOES.md` — confirme a última Etapa e `DEC-0xx` (próximo deve ser `Etapa 41` / `DEC-050`).
  2. `tests/multiplayer_test_runner.gd` — confirme o último teste `Txx` (próximo deve ser `T58`, sem colidir IDs).

## 2. Mapa de Arquivos & APIs do Escopo `SP4`
Estes são os arquivos principais sob sua responsabilidade no `SP4`:
- **Inimigos & IA:**
  - `src/systems/enemies/enemy_base.gd` (`MASK_LOS`, `TARGET_EVAL_INTERVAL`, `FPS_MELEE_KEEP_DISTANCE = 1.65`, `FPS_MELEE_MIN_SEPARATION = 1.35`, `apply_damage`, `apply_slow`, `apply_burn`, `apply_shock`, `apply_wave_scaling`, `_select_best_target`, `_score_candidate`, `_has_line_of_sight`, `_perform_attack`, `_get_next_move_point`).
  - `src/systems/enemies/enemy_boss.gd` (`STRIKE_RADIUS = 4.2`, `STRIKE_TELEGRAPH_TIME = 1.6`, `STRIKE_DAMAGE = 55.0`, `apply_damage`).
  - `src/systems/enemies/enemy_support.gd` (`SUPPORT_PULSE_INTERVAL = 3.8`, `HEAL_RADIUS = 7.5`, `HEAL_AMOUNT = 20.0`, `EMP_RADIUS = 8.5`, `EMP_DURATION = 2.6`, `trigger_support_pulse`).
  - `src/systems/enemies/enemy_artillery.gd`, `enemy_brute.gd`, `enemy_runner.gd`, `enemy_horde.gd`.
- **Combate, Críticos & Feedback:**
  - `src/systems/combat/projectile.gd` (hitscan Sniper, primeiro tick rápido M41, detecção de impacto, `apply_damage`).
  - `src/systems/ui/crosshair_overlay.gd` (hit marker de acerto / crítico).
  - `src/core/event_bus.gd` e `src/systems/combat/floating_text_3d.gd`.
- **Ondas, Roguelike & Dados `.tres`:**
  - `src/systems/waves/wave_director.gd` (`STAGE_HP_CURVE`, `get_wave_hp_multiplier`, `get_wave_damage_multiplier`, `spawn_single_enemy_server`, `start_waves`).
  - `src/systems/roguelike/roguelike_manager.gd` e `src/systems/roguelike/stat_container.gd`.
  - `src/data/resources/weapons/*.tres`, `src/data/resources/enemies/*.tres`, `src/data/resources/waves/*.tres`, `src/data/resources/cards/*.tres`.

**Arquivos fora do seu escopo (evite alterar salvo hook mínimo indispensável):**
- `src/maps/*` e shaders de terreno (`SP2`), `fps_viewmodel_*`, `src/systems/turrets/*` e `core_machine.gd` (já fechados no `SP3`, preserve a sinergia criogênica `+20%` da `DEC-048` e a economia `MK.I–V` da `DEC-049`).

## 3. Regras Inegociáveis Específicas para o `SP4`
1. **Zero `OmniLight3D` dinâmica ou piscante (`DEC-023`, `DEC-025`):** nunca adicione `OmniLight3D` em telegráficos, efeitos de crítico, pulsos do `EnemySupport` ou ataques do `EnemyBoss`. Use apenas emissivo controlado, `TelegraphZoneVFX` e partículas leves.
2. **Host Autoritativo (`DEC-006`):** cálculo de ponto crítico (*headshot/weakpoint*), *stagger*, decisões de IA, dano, status elementais e escalonamento de ondas pertencem exclusivamente ao Host (Peer 1).
3. **Respeitar Separação Melee FPS (`DEC-035`) & Navegação nos 5 Biomas:** preserve `FPS_MELEE_KEEP_DISTANCE = 1.65` / `FPS_MELEE_MIN_SEPARATION = 1.35` (inimigos nunca devem invadir a lente da câmera FPS) e não quebre rotas/folga (`> 3.6m` do Colosso) no `NavigationValidator`.
4. **Paridade FPS + Isométrica & PC/Xbox:** o sistema de crítico deve recompensar mira precisa em FPS/ADS sem prejudicar ou impossibilitar o combate na câmera Isométrica; textos flutuantes e HUD sempre em **PT-BR**.
5. **Tipagem estrita e código limpo:** sem lógica duplicada entre classes de inimigos (centralize helpers em `EnemyBase`), preservando comentários/docstrings existentes fora do seu escopo.

---

## 4. Plano Detalhado do `SP4` (Executar 1 Micro-Fase por Vez)

### Micro-Fase `SP4.1` — Pontos Críticos (*Headshot*), Reação a Impacto & Legibilidade de Ataque (`Etapa 41` / `DEC-050` / `T58`)
1. **Sistema de Ponto Crítico (*Weakpoint / Headshot*) Autoritativo no Host:**
   - Definir volume/altura de ponto fraco por classe em `EnemyBase` (ex.: cefalotórax/olhos frontais nas aranhas/corredores, núcleo dorsal exposto no `Brute` e no `EnemyBoss`) com multiplicador calibrado (`1.65x` em comuns/corredores, `1.50x` em `Brute`/`Artillery`/`Support`, `1.40x` no `Colosso`).
   - Em `Projectile`, detectar se `hit_pos` atingiu o ponto crítico do alvo e propagar `is_critical: bool` para o dano no Host e para o feedback visual.
2. **Feedback de Crítico & *Hit Stagger* (Reação Física ao Impacto):**
   - Exibir *hit marker* diferenciado (dourado/vermelho ampliado) em `CrosshairOverlay` + texto flutuante (`CRÍTICO!`) ao acertar ponto fraco.
   - Adicionar micro-recuo visual (*hit stagger* no rig + breve desaceleração de `0.08–0.14s` com cooldown interno) em unidades leves (`Horde`, `Runner`, `Artillery`, `Support`), mantendo resistência/imunidade a *stunlock* em `Brute` e `EnemyBoss`.
3. **Telegráficos de Ataque Mais Legíveis (Zero `OmniLight3D`):**
   - Antecipação visual clara antes do ataque melee, do disparo do `EnemyArtillery` e do pulso cura/EMP do `EnemySupport` (emissivo controlado + `TelegraphZoneVFX`), legível em Isométrica e FPS.

### Micro-Fase `SP4.2` — IA Coordenada, Flanqueamento & Encontros de Chefe (`Etapa 42` / `DEC-051` / `T59`)
1. **Flanqueamento Inteligente & Distribuição Entre Rotas:**
   - Evoluir `_select_best_target()` e `_get_next_move_point()` em `EnemyBase` para distribuir `EnemyRunner`/`EnemyHorde` entre pontes, acessos cardinais e flancos elevados do `SP2` (evitando fila única previsível).
2. **Coordenação Entre Papéis Inimigos:**
   - **`EnemySupport`:** priorizar escoltar `Brute`/`EnemyBoss` ou grupos feridos, disparando pulso EMP (`EMP_RADIUS = 8.5`) preferencialmente quando houver torretas ativas no raio.
   - **`EnemyArtillery`:** manter distância segura com linha de visão (`_has_line_of_sight`) e reposicionar-se ao ser flanqueado de perto por um jogador.
   - **`EnemyBrute`:** liderar a linha de frente focando barreiras/torretas que travam o avanço do enxame.
3. **Encontros de Chefe Mais Ricos (`EnemyBoss` — Colosso de Cerco):**
   - Diferenciar claramente **Fase 1 (`100%–55%` HP)** e **Fase 2 (`< 55%` HP)** com nova cadência de ataques telegrafados (`STRIKE_RADIUS`, onda sísmica ou barragem dupla com janela justa de esquiva via Pulo/Dash/Sprint do `SP2.4`) e exposição temporária do ponto crítico após o golpe pesado.

### Micro-Fase `SP4.3` — Balanceamento Global (Armas, Cartas & Ondas 1–10) (`Etapa 43` / `DEC-052` / `T60`)
1. **Substituir Valores `TBD` por Curva Calibrada de TTK (*Time-to-Kill*):**
   - Calibrar dano base, pente, cadência e recarga das 4 armas (`Assalto M41`, `Plasma VX-9`, `Lança-Granadas M79`, `Sniper Longshot`) em harmonia com a economia `MK.I–V` da `DEC-049` (`SP3.3`), garantindo combate ativo essencial em todas as ondas.
2. **Escalonamento Solo vs Co-op (1–4 Jogadores) nas Ondas 1–10:**
   - Calibrar `get_wave_hp_multiplier()`, `get_wave_damage_multiplier()` e densidade de spawn em `WaveDirector` para que **1 jogador** tenha ritmo justo e tenso e **2–4 jogadores** escalem em volume/resistência (Onda 5 Boss, Onda 8 Mini-Boss e Onda 10 com 2 Colossos) sem virar *bullet sponge*.
3. **Auditoria das 24 Cartas Roguelike & Sinergias:**
   - Equilibrar raridades, tetos de multiplicadores e sinergias (`Queimadura`, `Choque`, `Criogenia`, `Choque Térmico`, `Tempestade Voltaica`, `Overdrive` de torretas), mantendo a sinergia criogênica das cartas coerente com a fragilização da `FreezeTurret` (`DEC-048`), e atualizar a seção de pendências `TBD` em `docs/CHANGELOG_DECISOES.md`.

---

## 5. Protocolo Obrigatório de Entrega e Validação (a cada micro-fase: `SP4.1`, `SP4.2`, `SP4.3`)
Você só deve dar uma micro-fase como concluída depois de cumprir todos os 4 itens abaixo:
1. **Changelog:** registrar nova Etapa sequencial (`Etapa 41` / `42` / `43`) e nova `DEC-0xx` (`DEC-050` / `051` / `052`) em `docs/CHANGELOG_DECISOES.md`.
2. **Testes Automatizados + Showcase:** adicionar o próximo teste sequencial (`T58` para `SP4.1`, `T59` para `SP4.2`, `T60` para `SP4.3`) em `tests/multiplayer_test_runner.gd` cobrindo toda a lógica nova, além de capturas `--role=showcase` dedicadas em **Isométrica + Close-Up FPS** (crítico/telegráfico no `SP4.1`, chefe/coordenação no `SP4.2`).
3. **Executar e reportar a saída real de todas as verificações:**
   - Importação: `--headless --path . --import` (`exit 0`)
   - Solo UI/Forward+: `--path . res://tests/multiplayer_test_runner.tscn -- --role=solo` (`SOLO_UI_TEST_PASSED`, **sem** `--headless`, `STDERR` limpo)
   - Showcase Visual Vulkan `Forward+`: `--path . res://tests/multiplayer_test_runner.tscn -- --role=showcase` (abrir e inspecionar as imagens geradas para garantir zero clipping, zero flicker e telegráficos legíveis)
   - Suíte Multiplayer 4 instâncias (`--headless`): 1 `--role=host` + 3 `--role=client --idx=1..3` na mesma porta (`HOST_ALL_TESTS_PASSED`, `CLIENT_1..3_ALL_TESTS_PASSED`, `STDERR` limpo).
4. **Ritmo de trabalho:** antes de editar qualquer arquivo, inspecione `docs/CHANGELOG_DECISOES.md`, `tests/multiplayer_test_runner.gd`, `src/systems/enemies/enemy_base.gd` e `src/systems/combat/projectile.gd`, e **apresente primeiro o plano objetivo da micro-fase `SP4.1`** para minha aprovação.
```
