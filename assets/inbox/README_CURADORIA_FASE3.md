# Curadoria Gratuita — Fase 3 (Drop-in Automático `assets/inbox/`)

O sistema **`InboxAssetLoader`** (`src/core/inbox_asset_loader.gd`) já está ativo no jogo!
Enquanto você não colocar arquivos aqui, o jogo usa automaticamente os **novos modelos PBR industriais AA** construídos na Etapa 16.
Assim que você baixar e soltar qualquer `.fbx`, `.glb` ou `.gltf` nas pastas abaixo, o Godot troca automaticamente na próxima inicialização — sem mexer em nenhuma linha de código.

---

## 1. Soldado & Animações 8 Direções — Mixamo (100% Gratuito)

- Portal oficial: **https://www.mixamo.com/** (conta Adobe gratuita)
- Pasta destino: `assets/inbox/soldier/`

### Passo a passo:
1. Em **Characters**, escolha **`Vanguard By T. Choonyung`** (armadura tática próxima ao mockup) ou **`SWAT Guy`** / **`Exo Gray`**.
2. Baixe o personagem em **`T-Pose`** (ou **`Rifle Aiming Idle`**) como **FBX Binary (`.fbx`)**, **With Skin**, **60 fps** e salve como **`soldier.fbx`** (ou `vanguard.fbx`) em `assets/inbox/soldier/`.
3. Na aba **Animations**, baixe os clipes abaixo como **FBX Binary (`.fbx`)**, **Without Skin**, **60 fps**, marcando **`In Place`** nos clipes de movimento:
   - `Rifle Aiming Idle` -> salve como `idle.fbx`
   - `Rifle Run` (`In Place`) -> salve como `rifle_run.fbx`
   - `Run Backward` (`In Place`) -> salve como `run_backward.fbx`
   - `Strafe Left` (`In Place`) -> salve como `strafe_left.fbx`
   - `Strafe Right` (`In Place`) -> salve como `strafe_right.fbx`
   - `Firing Rifle` -> salve como `firing_rifle.fbx`
   - `Reloading` -> salve como `reloading.fbx`
   - `Stand To Roll` -> salve como `roll.fbx`
   - `Dying` -> salve como `death.fbx`

> O `InboxAssetLoader` mescla todos os `.fbx` da pasta automaticamente na `AnimationLibrary "mixamo"` e cria um **`AnimationTree` com `BlendSpace2D` em 8 direções**!

---

## 2. Torretas, CORE, Inimigos e Armas — Sketchfab (Gratuito CC0 / CC-BY)

Baixe em formato **`.glb`** ou **`.gltf`** (se vier `.zip`, extraia na subpasta correspondente):

| Categoria | Subpasta | Nomes reconhecidos automaticamente | Links gratuitos filtrados (Sketchfab Free + Downloadable) |
| :--- | :--- | :--- | :--- |
| **Reator CORE** | `assets/inbox/core/` | `core_reactor.glb`, `core.glb`, `reactor.glb` | [Sci-Fi Reactor Core (Free + Downloadable)](https://sketchfab.com/search?q=sci+fi+reactor+core&type=models&features=downloadable&price=free) |
| **Torreta Metralhadora** | `assets/inbox/turrets/` | `auto_turret.glb`, `auto.glb` | [SciFi Turrets Collection — MSGDI (Free)](https://sketchfab.com/3d-models/scifi-turrets-collection-2b2d5a013a0e49b1963c1898b9d50e0e) |
| **Torreta Canhão** | `assets/inbox/turrets/` | `cannon_turret.glb`, `cannon.glb` | [Turrets Collection — PsychoSTS (Free)](https://sketchfab.com/3d-models/turrets-collection-f92f6c78113144fc892f0df0498df2da) |
| **Torreta Congelamento** | `assets/inbox/turrets/` | `freeze_turret.glb`, `freeze.glb` | [Sci-Fi Turrets (Free + Downloadable)](https://sketchfab.com/search?q=sci+fi+turret&type=models&features=downloadable&price=free) |
| **Inimigo Corredor** | `assets/inbox/enemies/` | `enemy_runner.glb`, `runner.glb` | [Alien Spider — Norah (CC-BY)](https://sketchfab.com/3d-models/alien-spider-09c9b87564554f48b099310f12420d2f) |
| **Horda / Artilharia / Brutamonte / Suporte / Boss** | `assets/inbox/enemies/` | `enemy_horde.glb`, `enemy_artillery.glb`, `enemy_brute.glb`, `enemy_support.glb`, `enemy_boss.glb` | [Alien Creatures & Mechs (Free + Downloadable)](https://sketchfab.com/search?q=alien+monster&type=models&features=downloadable&price=free) |
| **Armas (4 slots)** | `assets/inbox/weapons/` | `weapon_assault.glb`, `weapon_plasma.glb`, `weapon_grenade.glb`, `weapon_sniper.glb` | [Sci-Fi Rifles PBR (Free + Downloadable)](https://sketchfab.com/search?q=sci+fi+rifle+pbr&type=models&features=downloadable&price=free) |

---

## Como o Godot importa?
1. Coloque os arquivos nas subpastas acima.
2. Abra o projeto no editor Godot 4.7.2 (ou rode `--headless --import`) para gerar os `.import`.
3. Inicie a partida: o `InboxAssetLoader` aplica ajuste automático de escala (`AABB`), materiais e animações instantaneamente.
