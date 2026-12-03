# Estudo Técnico — Inserção de Assets 3D e Texturas no Projeto Frontline (Godot 4.7.2)

**Versão:** 1.0  
**Escopo:** Evolução visual de cenários, soldados, armas, torretas, monstros e materiais PBR mantendo **leitura tática top-down**, desempenho cooperativo (4 jogadores + hordas) e compatibilidade com a arquitetura atual.

---

## 1. Diagnóstico do Estado Atual
Atualmente o projeto usa **geometria procedural (`Box/Cylinder/Sphere/Capsule/Prism`) + shaders customizados (`desert_terrain.gdshader`, `energy_shield.gdshader`, `hazard_metal.gdshader`) + texturas PBR procedurais em tempo de execução (`ProceduralTextures` via `FastNoiseLite`)**.

Essa estratégia acelera validação de gameplay, colisão, navmesh e rede, mas tem um teto estético evidente para silhuetas orgânicas (soldados e inimigos) e hard-surface complexo (torretas, veículos e ruínas).

---

## 2. Formato e Pipeline Oficial Recomendado para Godot 4.7.2

### 2.1 Formato Padrão: `glTF 2.0` (`.glb`)
- **Preferir `.glb` binário** (em vez de `.fbx` ou `.obj`):
  - Suporte nativo de primeira classe na Godot 4 sem dependência de conversores externos.
  - Embute malha, normais, UVs, skeleton/armature, animações (`AnimationPlayer`) e texturas PBR em um único arquivo versionável no Git (ou em par com texturas `.png`/`.webp` separadas para reuso).
- **Escala obrigatória:** `1 unidade = 1 metro` (`1u = 1m`), eixo `+Y` para cima, frente do modelo alinhada a `-Z` (padrão Godot `look_at`).
- **Importação controlada:** sempre manter os `.import` ou configurar via `Advanced Import Settings` (`physics/shape_type = None` nos `.glb` puramente visuais — a colisão continua sendo **primitiva simples** no root de colisão para não pesar na Jolt Physics nem quebrar `NavigationRegion3D`).

### 2.2 Organização de Pastas Proposta
```text
assets/
├── models/
│   ├── characters/
│   │   ├── soldier_frontline.glb
│   │   └── animations/
│   ├── enemies/
│   │   ├── enemy_horde.glb
│   │   ├── enemy_runner.glb
│   │   ├── enemy_brute.glb
│   │   └── enemy_artillery.glb
│   ├── weapons/
│   │   ├── assault_rifle.glb
│   │   ├── plasma_rifle.glb
│   │   ├── grenade_launcher.glb
│   │   └── sniper_rifle.glb
│   ├── structures/
│   │   ├── core_reactor.glb
│   │   ├── turret_pad.glb
│   │   ├── auto_turret.glb
│   │   ├── cannon_turret.glb
│   │   ├── freeze_turret.glb
│   │   └── defense_barrier.glb
│   └── environment/
│       ├── rocks_desert_pack.glb
│       ├── containers_scifi.glb
│       └── ruins_outpost.glb
└── textures/
    └── pbr/               # Albedo, NormalGL, ORM (AO+Roughness+Metallic empacotado)
```

---

## 3. Fontes Gratuitas e Comerciais Seguras (Licença CC0 / MIT)

| Fonte | Especialidade | Licença | Uso Ideal no Frontline |
| :--- | :--- | :--- | :--- |
| **Kenney.nl** (Sci-Fi / Space / Blaster Kits) | Hard-surface estilizado e limpo | **CC0 (Domínio Público)** | Bases de torreta, contêineres, barricadas, armas modulares |
| **Quaternius** (Universal Sci-Fi / Monsters / Mechs) | Personagens rigged + criaturas + props | **CC0 (Domínio Público)** | Soldado base com skeleton, enxame/horda, brute e artilharia |
| **Poly Pizza** | Props low/mid-poly leves | CC0 / CC-BY 3.0 | Rochas, antenas, caixotes, destruíveis secundários |
| **AmbientCG / Poly Haven** | Texturas PBR reais (`Albedo`, `NormalGL`, `Roughness`, `AO`) | **CC0 (Domínio Público)** | Areia, concreto rachado, rocha desértica, metal oxidado |
| **Mixamo** | Animações humanoid (idle, run, strafe, shoot, death, revive) | Gratuito (uso em jogos; atenção a redistribuição de source aberta) | Biblioteca de movimento do soldado exportada para `.glb` |
| **Blender + Tripo/Meshy + Retopologia** | Prototipação rápida de monstros únicos | Própria | Silhuetas exclusivas após passagem de retopologia e UV limpa |

> **Atenção importante de canal Normal Map:** a Godot 4 usa padrão **OpenGL (`+Y` up)**. Ao baixar de sites PBR (como AmbientCG), sempre baixar **`NormalGL`** — nunca `NormalDX` (ou marcar inversão do canal Y no importador da Godot).

---

## 4. Orçamento Técnico (Performance em Câmera Top-Down + Horda)

Como a câmera é elevada (~20m de altura e FOV 46°), microdetalhes abaixo de 1 cm não são visíveis — **silhueta + leitura de material + emissivo funcional** valem muito mais que milhões de polígonos:

| Categoria | Triângulos Alvo (LOD0) | Textura Máxima | Sombras |
| :--- | :--- | :--- | :--- |
| **Soldado (Player)** | `4.000 – 9.000 tris` | `1024x1024` | `Cast Shadows = On` |
| **Arma (equipável)** | `800 – 2.500 tris` | `512x512` | `On` |
| **Inimigo Horda / Corredor** | `1.200 – 3.000 tris` | `512x512` (atlas compartilhado) | `On` (ou simples em hordas > 60) |
| **Inimigo Brute / Artilharia** | `3.500 – 7.000 tris` | `1024x1024` | `On` |
| **Torreta (Base + Cabeçote)** | `2.000 – 5.000 tris` | `1024x1024` | `On` |
| **CORE Central** | `8.000 – 15.000 tris` | `2048x2048` | `On` |
| **Rochas / Contêineres / Props** | `400 – 2.500 tris` | `1024x1024` (trim sheet) | `On` |

---

## 5. Estratégia de Integração Sem Quebrar Gameplay nem Rede

A arquitetura atual do Frontline já separa **lógica/colisão** de **malha visual**:

1. **Soldados (`player_soldier.tscn`):** substituir apenas os filhos de `VisualRig` por uma instância de `soldier_frontline.glb` com `AnimationTree` (`Idle/Run` em blendspace 2D direcional relativo à mira twin-stick!). Manter `CollisionShape3D`, `CameraPivot`, `MuzzlePoint` e lógica intactos.
2. **Torretas (`defense_structure.gd` + filhos):** manter `BaseCollision` + `WorldHpBar` + `TurretHead` (que gira no eixo `Y` via `look_at`). Trocar apenas os `MeshInstance3D` dentro de `VisualBase` e `TurretHead/VisualBarrel`.
3. **Inimigos (`enemy_*.tscn`):** substituir apenas o `VisualRig` pelo `.glb` animado + `AnimationPlayer`, preservando `CollisionShape3D`, `NavigationAgent3D` e sinalização de cor/emissivo de estado (`Slow`, `Burn`, `Shock`).
4. **Ambiente (`outpost_alpha.gd`):** usar **Trim Sheets PBR** para contêineres/bunkers/bases de torretas e **MultiMeshInstance3D** para pedregulhos decorativos sem colisão (custo de draw call próximo de zero).
5. **Replicação Multiplayer:** modelos 3D e texturas são **100% client-side** (apenas referenciados via `.tscn`). O tráfego de rede não aumenta ao trocar blocos por `.glb`!

---

## 6. Roadmap Recomendado de Substituição (Etapa Futura de Arte)
1. **Fase A — Terreno & Trim Sheet Sci-Fi:** baixar pack `AmbientCG` (areia + rocha + metal) e substituir o ruído procedural do chão e contêineres.
2. **Fase B — Bases & Torretas:** importar modelos hard-surface `.glb` para o CORE e as 4 estruturas mantendo exatamente os mesmos raios de colisão (`0.85m` / `1.4m x 0.45m`).
3. **Fase C — Soldado + 4 Armas + Mixamo:** configurar `soldier.glb` com `BoneAttachment3D` na mão direita para trocar dinamicamente entre Rifle, Plasma, Lança-Granadas e Sniper.
4. **Fase D — Bestiário + Shaders de Dano/Status:** substituir os 4 inimigos por `.glb` com animação de caminhada, ataque, congelamento, queimadura e choque.
