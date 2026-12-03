# Game Design Document (GDD) — Versão 0.1
**Projeto:** Frontline  
**Gênero:** Ação Cooperativa / Twin-Stick Shooter / Tower Defense / Roguelike de Cartas  
**Plataforma Alvo:** PC  
**Engine:** Godot 4 (versão exata `TBD` — ver `DEC-001`)  
**Jogadores:** 1 a 4 jogadores (cooperativo com placar competitivo saudável)  
**Status do Documento:** Versão 0.1 (Etapa 1 — Aguardando revisão e validação das decisões `DEC-001` a `DEC-012`)

> [!IMPORTANT]
> Todos os valores numéricos de balanceamento (HP, dano, custos, cooldowns, duração de ondas, probabilidades de cartas e pontuações) estão intencionalmente marcados como **`TBD`** (*To Be Defined*) nesta versão 0.1, sendo calibrados apenas após validação prática a partir do Vertical Slice (Etapa 3) e etapas de balanceamento.

---

## 1. Visão Geral

### 1.1. Conceito
**Projeto Frontline** é um jogo cooperativo de ação para PC (1 a 4 jogadores) visto de uma câmera 3D elevada (top-down / isométrica moderada), que combina o combate direto e frenético de um **twin-stick shooter** com o posicionamento tático de **tower defense** e a construção de builds dinâmicas de um **roguelike de cartas**.

Os jogadores controlam soldados enviados para defender uma instalação central (**CORE**) em mapas amplos e táticos. Em vez de assistir passivamente às defesas trabalharem, a equipe precisa explorar o terreno, coletar recursos, construir e manter estruturas defensivas, flanquear inimigos, usar coberturas ativas e adaptar suas builds a cada onda até derrotar o cerco final.

### 1.2. Pilares Fundamentais do Gameplay
1. **Participação Ativa:** As torretas sustentam linhas e criam sinergias, mas não vencem sozinhas; o jogador combate, mira, se esquiva, repara e opera o campo de batalha o tempo todo.
2. **Defesa Estratégica:** Posicionamento inteligente, escolha de estruturas complementares e priorização de rotas vulneráveis são decisivos; construções aleatórias falham contra a variedade de inimigos.
3. **Mobilidade e Posicionamento:** Mapas amplos com múltiplas frentes, rotas de rotação e coberturas obrigam a equipe a se movimentar e abandonar a zona imediata do CORE.
4. **Construção de Builds (Roguelike):** Cartas e equipamentos transformam drasticamente a sinergia entre armas, habilidades do soldado e comportamento das torretas dentro da mesma partida.
5. **Cooperação com Competição Saudável:** A vitória ou derrota pertence à equipe, mas um placar individual transparente premia quem mais contribuiu (combate, dano a elites, defesa e suporte), sem incentivar sabotagem ou acúmulo egoísta.

### 1.3. Referências de Design (Exclusivamente Mecânicas)
- **Helldivers:** Pressão constante de hordas, sensação de combate cooperativo intenso e necessidade de coordenação tática sob fogo.
- **Ratchet & Clank: Full Frontal Assault:** Integração fluida entre combate direto em terceira pessoa/ação e instalação ativa de defesas de base.
- **Deadzone: Rogue:** Progressão roguelike intra-partida com armas variadas, equipamentos e escolhas de aprimoramento que mudam o estilo de jogo.
- **Tower Defense Tradicional:** Gestão econômica de recursos, cobertura de rotas, criação de *chokepoints* e sinergias elementais/funcionais entre torres.

---

## 2. Objetivos da Partida e o CORE

### 2.1. Função do CORE
O **CORE** é a máquina central da instalação e o objetivo primário da missão. Se sua integridade estrutural (`CORE HULL`) atingir zero, a partida termina **imediatamente em derrota para toda a equipe**.

### 2.2. Camadas de Proteção
1. **`OUTPOST SHIELD` (Escudo Externo):** Primeira barreira de defesa da instalação.
   - *Funcionamento recomendado (`DEC-004`):* Absorve 100% do dano recebido enquanto ativo (exceto habilidades especiais de chefes/unidades anti-escudo, caso definidas futuramente como `TBD`). Inicia regeneração automática após `TBD` segundos sem o CORE sofrer dano; caso quebrado completamente, entra em tempo de reinicialização (`TBD` s) antes de voltar a carregar.
   - *Alternativas:* Regeneração apenas entre ondas; ou absorção parcial (`TBD`%) permitindo desgaste direto do casco em ataques pesados.
2. **`CORE HULL` (Integridade Física):** Estrutura vital do CORE.
   - *Funcionamento recomendado (`DEC-004`):* Não regenera passivamente; só pode ser recuperada em pequena escala por ferramentas/cartas específicas de suporte ou eventos de missão (`TBD`), tornando a proteção do escudo essencial.

### 2.3. Estados Visuais, Sonoros e de HUD do CORE
| Estado | Gatilho | Leitura Visual no Mundo | Feedback no HUD e Áudio |
| :--- | :--- | :--- | :--- |
| **Operacional** | `OUTPOST SHIELD` > `TBD`% e sem dano recente | Campo de energia estável (azul/ciano), núcleo pulsante suave. | Barras estáveis; som ambiente tecnológico constante. |
| **Sob Ataque** | Recebeu dano nos últimos `TBD` s | Ondulações no domo de escudo no ponto de impacto; faíscas. | Pulso de alerta na barra do CORE + marcador direcional/minimapa + alarme tático leve. |
| **Escudo Comprometido** | `OUTPOST SHIELD` == 0 (ou abaixo de `TBD`%) | Domo externo desligado/estilhaçado; faíscas de sobrecarga no casco. | Barra de escudo em alerta/recarga; aviso sonoro distinto de quebra de escudo. |
| **Integridade Crítica** | `CORE HULL` <= `TBD`% | Fumaça escura, chamas controladas, luz vermelha intermitente no núcleo. | Borda/ícone do CORE pulsando em vermelho no HUD + sirene intermitente moderada. |
| **Destruída** | `CORE HULL` == 0 | Sobrecarga visual, colapso do núcleo e onda de choque dramática. | Explosão sonora marcante, corte de combate e transição para Tela de Derrota. |

---

## 3. Loop de Gameplay e Estrutura das Partidas

### 3.1. Micro-Loop Momento a Momento
1. Ler ameaças e rotas ativas no campo de batalha.
2. Posicionar-se usando terreno/cobertura, mirar e combater hordas diretamente.
3. Coletar/obter sucatas de inimigos abatidos e pontos de interesse.
4. Construir, reparar, reabastecer ou sobrecarregar estruturas defensivas nos pontos certos.
5. Reagir a ataques simultâneos ao CORE, aliados caídos ou flanqueamentos.

### 3.2. Macro-Loop (7 Fases da Partida)
| Fase | Nome | Objetivo Principal | Gatilho de Transição / Duração |
| :---: | :--- | :--- | :--- |
| **1** | **Preparação** | Desembarque, reconhecimento do mapa, coleta inicial e posicionamento das primeiras defesas. | Timer inicial (`TBD` s) ou confirmação de *Pronto* pela equipe. |
| **2** | **Onda de Inimigos** | Sobreviver ao ataque coordenado das hordas defendendo CORE, estruturas e aliados. | Todos os inimigos da onda eliminados. |
| **3** | **Recompensas** | Recebimento de bônus de onda e seleção roguelike de cartas (1 de 3) por jogador (`DEC-007`). | Todos os jogadores selecionarem sua carta ou fim do timer (`TBD` s). |
| **4** | **Reorganização** | Reparar estruturas danificadas, ajustar defesas, comprar equipamentos e reposicionar-se. | Timer de intervalo (`TBD` s) ou confirmação de *Pronto*. |
| **5** | **Intensificação** | Ondas intermediárias/avançadas com novas categorias de inimigos, múltiplas rotas simultâneas e modificadores. | Progressão automática por índice de onda (`TBD` ondas totais). |
| **6** | **Cerco Final** | Onda climática com Chefe(s) e pressão máxima em múltiplas frentes. | Derrota do Chefe e eliminação dos remanescentes da onda final. |
| **7** | **Resultado** | Exibição de Vitória ou Derrota, placar completo, estatísticas da equipe e recompensas permanentes. | Retorno ao lobby ou nova partida. |

---

## 4. Movimentação, Controles e Câmera

### 4.1. Movimentação e Controles do Soldado
- **Movimento livre em 8 direções** (WASD ou analógico esquerdo), desacoplado da direção da mira.
- **Mira independente em 360° no plano horizontal:** cursor do mouse com raycast no plano do chão/altura do alvo (Teclado+Mouse) ou analógico direito (Gamepad), garantindo resposta precisa de *twin-stick shooter*.
- **Disparo independente:** atirar e recarregar enquanto se move ou recua taticamente.
- **Esquiva / Dash:** impulso rápido direcional com tempo de recarga (`TBD` s) e breve janela de evasão (`TBD` s) para escapar de cercos e projéteis lentos.
- **Interação Contextual:** tecla única para construir/reparar/sobrecarregar estruturas, coletar caixas de recursos ou reanimar aliados próximos.
- **Suporte de Entrada:** Teclado + Mouse como padrão principal de PC, com suporte planejado a Controle/Gamepad (com assistência sutil de mira opcional apenas para controle).

### 4.2. Análise e Especificação da Câmera Cooperativa
A câmera será **3D elevada em perspectiva top-down / isométrica moderada** (ângulo de inclinação `TBD`° e distância base `TBD` m), permitindo leitura clara de silhuetas, elevações de terreno, projéteis e alcance das torretas.

**Comparativo de Modelos para 1–4 Jogadores em Mapas Grandes:**

| Modelo | Prós | Contras | Adequação aos Pilares |
| :--- | :--- | :--- | :--- |
| **A. Câmera Individual por Jogador (Online/LAN) [RECOMENDADA — `DEC-002`]** | Permite que os 4 jogadores explorem rotas distantes ao mesmo tempo sem restringir movimento nem perder zoom/legibilidade. | Não suporta co-op local em tela única sem split-screen. | **Máxima:** atende plenamente ao Pilar 3 (evitar equipe presa perto do CORE). |
| **B. Câmera Compartilhada com Zoom Dinâmico** | Funciona em co-op local na mesma tela. | Quando jogadores se separam em mapa grande, o zoom afasta demais (perde leitura) ou bloqueia movimentação nas bordas. | **Baixa:** prejudica mapas amplos e combate twin-stick preciso. |
| **C. Split-Screen (Co-op Local)** | Mantém independência local. | Reduz campo de visão por jogador e multiplica custo de renderização (até 4 viewports). | **Média:** pode ser considerada apenas no futuro para co-op local, não como base inicial. |

**Requisitos de Legibilidade da Câmera:**
- **Transparência / Recorte de Oclusão:** Estruturas altas ou rochas entre a câmera e o jogador/inimigos devem aplicar transparência localizada (*dithered fade*) ou contorno (*silhouette outline*) para nunca esconder personagens.
- **Indicadores de Borda de Tela:** Quando aliados estiverem fora da viewport, exibir setas direcionais discretas com cor do jogador, estado de vida e distância; o mesmo para alertas de ataque ao CORE.

---

## 5. Personagens, Combate e Especializações Emergentes

### 5.1. Identidade Sem Classes Rígidas
Não há seleção fixa de classe no início da partida. Todos os jogadores iniciam como soldados versáteis e constroem sua função tática dinamicamente por meio das **armas equipadas, equipamentos complementares e cartas roguelike**.

**Estilos Emergentes Previstos:**
- **Engenheiro:** Foco em velocidade de reparo, sobrecarga de torretas, redução de custo e eficiência defensiva.
- **Assalto:** Mobilidade, recarga de dash, cadência de tiro e combate em linha de frente.
- **Artilheiro:** Alto dano explosivo/pesado contra brutamontes, chefes e aglomerados.
- **Técnico:** Controle de multidão (choque/gelo), drones de suporte, escudos portáteis e debuffs.

### 5.2. Equipamentos e Habilidades Complementares
Catálogo previsto de equipamentos:
- Granadas táticas (fragmentação / PEM / criogênica).
- Escudo temporário portátil (barreira direcional ou domo local).
- Drones autônomos (ataque leve ou reparo móvel).
- Kit de reparo rápido de campo.
- Dispositivo de suporte (pulso de recarga de escudo / munição).
- Propulsores / Jetpack (salto rápido sobre obstáculos ou reposicionamento).
- Minas portáteis de implantação imediata.

**Capacidade Simultânea (`DEC-010`):** Recomenda-se limitar a **1 Esquiva/Dash fixo + 2 slots de equipamentos ativos** + botão de interação contextual, evitando sobrecarga de atalhos no HUD e mantendo escolhas significativas.

### 5.3. Estado Abatido e Revive (`DEC-005`)
- Ao perder toda a vida em partida cooperativa (2–4 jogadores), recomenda-se que o jogador entre em estado **Abatido (*Downed*)** por `TBD` s, podendo ser reanimado por qualquer aliado próximo (rendendo pontuação cooperativa).
- Caso o tempo expire, o jogador entra em fila de respawn temporizado (`TBD` s) junto ao CORE (ou retorna no início da próxima onda), evitando punição frustrante de espera infinita.
- Em **1 jogador (solo)**, recomenda-se conceder cargas limitadas de auto-reanimação por partida (`TBD`) ou respawn temporizado enquanto o CORE sobreviver.

---

## 6. Sistema Modular de Armas

### 6.1. Arquitetura Modular
As armas serão definidas por dados (`WeaponData`), combinando comportamento de disparo (hitscan, projétil balístico, feixe contínuo, arco/explosivo, cone elemental), perfil de munição/calor, recarga ativa ou padrão e ganchos para modificadores de cartas.

### 6.2. Categorias e Recorte de Desenvolvimento
- **Etapa 3 (Vertical Slice):** 1 arma base funcional — **Fuzil de Assalto**.
- **Etapa 4 (Expansão — `DEC-009`):** Expandir para **3 a 4 armas** de comportamento nitidamente distinto (ex.: Fuzil de Assalto, Rifle de Plasma ou Disparador Elétrico, Lança-granadas ou Lança-chamas, Rifle de Precisão).

### 6.3. Tabela Inicial de Armas (Valores em `TBD`)

| Arma | Categoria | Tipo de Disparo | Alcance | Cadência | Dano Base | Munição / Recarga | Papel Tático Principal |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **Fuzil de Assalto** | Convencional | Projétil rápido | Médio (`TBD`) | Alta (`TBD`) | Médio (`TBD`) | Carregador (`TBD`) | Versátil para média distância e limpeza geral. |
| **Submetralhadora** | Convencional | Projétil rápido | Curto-Médio (`TBD`) | Muito Alta (`TBD`) | Baixo (`TBD`) | Carregador (`TBD`) | Mobilidade alta e combate próximo contra corredores. |
| **Rifle de Precisão** | Convencional | Hitscan / Alta veloc. | Longo (`TBD`) | Baixa (`TBD`) | Muito Alto (`TBD`) | Carregador (`TBD`) | Eliminar artilheiros, suportes e pontos fracos à distância. |
| **Metralhadora Pesada** | Pesada | Rajada contínua | Médio (`TBD`) | Muito Alta (`TBD`) | Médio-Alto (`TBD`) | Cinto / Aquecimento (`TBD`) | Supressão de hordas (penalidade leve de movimento ao disparar: `TBD`). |
| **Lança-foguetes** | Pesada | Projétil explosivo | Longo (`TBD`) | Muito Baixa (`TBD`) | Explosivo AoE (`TBD`) | Baixa (`TBD`) | Quebrar grupos densos, brutamontes e blindagens. |
| **Canhão Explosivo** | Pesada | Projétil pesado em arco/reto | Médio-Longo (`TBD`) | Baixa (`TBD`) | Alto AoE (`TBD`) | Carregador (`TBD`) | Demolição de alvos resistentes em corredores. |
| **Rifle de Plasma** | Energia | Projétil energético | Médio (`TBD`) | Média (`TBD`) | Médio-Alto (`TBD`) | Bateria / Calor (`TBD`) | Dano consistente contra escudos e armaduras. |
| **Laser** | Energia | Feixe contínuo | Médio-Longo (`TBD`) | Contínua (`TBD`) | Escalável (`TBD`) | Bateria / Calor (`TBD`) | Foco contínuo em alvos únicos prioritários. |
| **Disparador Elétrico** | Energia | Arco em cadeia | Curto-Médio (`TBD`) | Média (`TBD`) | Médio + Cadeia (`TBD`) | Bateria (`TBD`) | Atinge múltiplos inimigos próximos; base de sinergias elétricas. |
| **Lança-chamas** | Especial | Cone contínuo | Curto (`TBD`) | Contínua (`TBD`) | Contínuo + Queimadura (`TBD`) | Tanque (`TBD`) | Controle de área próxima e dano por tempo em hordas. |
| **Lança-granadas** | Especial | Granada com parábola | Médio (`TBD`) | Baixa (`TBD`) | Alto AoE (`TBD`) | Tambor (`TBD`) | Atingir inimigos atrás de coberturas e gargalos. |
| **Arma Criogênica** | Especial | Jato / Projétil frio | Curto-Médio (`TBD`) | Média-Alta (`TBD`) | Baixo + Lentidão (`TBD`) | Tanque (`TBD`) | Reduzir velocidade de corredores e preparar combos. |

---

## 7. Construção e Estruturas Defensivas

### 7.1. Fluxo e Validação de Posicionamento
1. Jogador seleciona uma estrutura na barra inferior (ou atalho numérico).
2. Modo de pré-visualização (*holograma*) é projetado no terreno indicando **alcance efetivo** e **estado válido (verde/ciano) ou inválido (vermelho)**.
3. O sistema valida localmente para feedback instantâneo e o **Host valida autoritativamente** antes de descontar sucatas e instanciar a estrutura.

**Regras Obrigatórias de Validação:**
- Proibida sobreposição com outras estruturas, jogadores ou obstáculos físicos.
- Dentro dos limites do mapa e fora de áreas proibidas (ex.: zonas de spawn inimigo ou perímetro imediato de colisão do CORE).
- Em terreno alcançável e navegável pelo jogador/construtor.
- **Anti-Bloqueio (`DEC-011`):** É proibido posicionar estruturas que fechem 100% de todas as rotas navegáveis entre os pontos de spawn e o CORE. Deve sempre existir ao menos um caminho viável.

### 7.2. Interação Ativa com Estruturas
As estruturas exigem manutenção e operação tática:
- **Reparo Manual:** Jogador aproxima-se e segura interação para restaurar integridade (`TBD` HP/s) — gera pontuação defensiva real quando repara dano sofrido em combate.
- **Reabastecimento / Recarga (conforme categoria):** Estruturas de alto impacto (ex.: Morteiro/Canhão) podem ter reserva de munição recarregável ou ganho de eficiência ao serem assistidas (`TBD`).
- **Sobrecarga Temporária:** Ação ativa com tempo de recarga (`TBD` s) que aumenta cadência/efeito da torreta temporariamente em momentos críticos.
- **Controle Manual (Opcional por estrutura):** Torretas compatíveis (ex.: Canhão ou Metralhadora) podem permitir que um jogador assuma a mira diretamente por tempo ou situação tática, ganhando precisão ou bônus (`TBD`).
- **Aprimoramentos & Prioridade de Alvo:** Upgrade de nível (`TBD` níveis) e alternância simples de prioridade (*Mais próximo*, *Mais forte*, *Mais próximo do CORE*).

### 7.3. Catálogo de Estruturas e Recorte Inicial
- **Etapa 3 (Vertical Slice):** 1 estrutura — **Metralhadora Automática**.
- **Etapa 4 (Expansão — `DEC-008`):** 4 estruturas distintas: **Metralhadora Automática**, **Torreta de Canhão**, **Torreta de Congelamento** (ou Tesla) e **Barreira Defensiva**. Demais estruturas entram na Etapa 6/expansões.

| Estrutura | Categoria | Custo Sucatas | Vida | Dano | Alcance | Cadência | Efeito Especial / Função |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Metralhadora Automática** | Torreta | `TBD` | `TBD` | Médio (`TBD`) | Médio (`TBD`) | Alta (`TBD`) | Base versátil contra Horda e Corredores. |
| **Torreta de Canhão** | Torreta | `TBD` | `TBD` | Muito Alto (`TBD`) | Longo (`TBD`) | Baixa (`TBD`) | Perfuração/impacto contra Brutamontes e Chefes. |
| **Torreta Tesla** | Torreta | `TBD` | `TBD` | Médio (`TBD`) | Curto-Médio (`TBD`) | Média (`TBD`) | Dispara arcos elétricos em múltiplos alvos agrupados. |
| **Torreta de Congelamento** | Controle | `TBD` | `TBD` | Baixo (`TBD`) | Curto-Médio (`TBD`) | Contínua/Pulso (`TBD`) | Aplica lentidão em área (`TBD`%); potencializa outras defesas. |
| **Lança-chamas (Torreta)** | Torreta | `TBD` | `TBD` | Contínuo (`TBD`) | Curto (`TBD`) | Contínua (`TBD`) | Aplica queimadura contínua em gargalos estreitos. |
| **Morteiro** | Artilharia | `TBD` | `TBD` | Alto AoE (`TBD`) | Muito Longo (`TBD`) | Muito Baixa (`TBD`) | Disparo indireto sobre obstáculos; exige zona cega mínima (`TBD`). |
| **Mina de Proximidade** | Armadilha | `TBD` | `TBD` | Alto AoE (`TBD`) | Gatilho curto (`TBD`) | Uso único (`TBD`) | Detonação automática por proximidade em rotas de passagem. |
| **Barreira Defensiva** | Fortificação | `TBD` | Muito Alta (`TBD`) | 0 | N/A | N/A | Redireciona fluxo inimigo, cria *chokepoints* e serve de cobertura. |
| **Gerador de Escudo** | Suporte | `TBD` | `TBD` | 0 | Raio local (`TBD`) | Contínuo (`TBD`) | Projeta escudo protetor temporário/recarregável sobre aliados e torretas próximas. |

---

## 8. Economia de Sucatas

### 8.1. Obtenção e Uso
- **Obtenção:** Inimigos abatidos concedem sucatas proporcionalmente à categoria, resistência e periculosidade (além de caches/objetivos secundários no mapa).
- **Usos:** Construção de torretas/minas/barreiras, aprimoramento de estruturas, compra/recarga de equipamentos táticos e modificações em campo.

### 8.2. Comparativo de Modelos Econômicos (`DEC-003`)

| Critério | Modelo A: Economia Individual | Modelo B: Economia Compartilhada [RECOMENDADO] | Modelo C: Híbrida (Coletivo + Cota Pessoal) |
| :--- | :--- | :--- | :--- |
| **Cooperação** | Média-Baixa: gera disputa por abates (*kill stealing*) para conseguir construir. | **Alta:** todos ganham juntos e focam em proteger a equipe e o CORE sem brigar por last-hit. | Alta, mas exige explicar duas reservas no HUD. |
| **Competição Saudável** | Mistura economia com disputa de farm, podendo gerar frustração em jogadores de suporte/engenheiro. | **Limpa:** a competição fica 100% no Placar Individual, sem prejudicar quem repara ou faz suporte. | Moderada. |
| **Equilíbrio (1–4 Jogadores)** | Difícil de balancear quando um jogador acumula e não constrói. | **Mais previsível:** o custo das defesas escala de forma clara com a entrada total de sucatas da partida. | Média complexidade de balanceamento. |
| **Risco Principal** | Jogador focado em suporte fica pobre e incapaz de construir. | Um jogador impulsivo gastar o fundo coletivo em local ruim. | Duplicação de interface/moedas (contraria diretriz de simplicidade na Seção 13.2). |
| **Mitigação / Complexidade** | Exigiria sistema de transferência de sucatas entre jogadores. | **Simples:** 1 saldo único sincronizado + **log transparente de entradas/gastos** + opção futura de voto/desmonte com reembolso parcial (`TBD`%). | Média-Alta. |

> [!TIP]
> **Recomendação para validação (`DEC-003`):** Adotar **Economia Compartilhada (Modelo B)** para todas as estruturas e equipamentos de defesa, mantendo a **pontuação individual completamente separada** no placar e exibindo um registro auditável de quem construiu/gastou o quê.

### 8.3. Transparência e Auditoria
- Feedback flutuante no mundo no local do abate/coleta: ex. `+5 SUCATAS` (valor meramente ilustrativo; valores reais `TBD`).
- Atualização imediata do saldo total no HUD.
- Registro interno (e consultável em painel/console de partida) de **entradas** (abates, bônus de onda, caches) e **despesas** (construção, upgrade, equipamento, por jogador e timestamp) para auditoria, balanceamento e visibilidade cooperativa.

| Fonte / Sumidouro | Tipo | Valor Base | Escalonamento por Jogadores | Observação |
| :--- | :--- | :---: | :---: | :--- |
| Inimigo Horda / Corredor | Entrada | `TBD` | `TBD` | Recompensa baixa, alto volume. |
| Brutamonte / Artilheiro / Suporte | Entrada | `TBD` | `TBD` | Recompensa média/alta conforme ameaça. |
| Chefe / Objetivo Secundário | Entrada | `TBD` | `TBD` | Grande injeção para reorganização. |
| Construção / Upgrade / Equipamento | Despesa | `TBD` | Fixo ou `TBD` | Validado exclusivamente pelo Host. |
| Reembolso por Desmonte | Entrada parcial | `TBD`% | N/A | Evita travar o time por erro de posicionamento. |

---

## 9. Placar Individual e Competição Saudável

### 9.1. Dados Exibidos por Jogador
- **Identificação:** Nome do jogador + **Cor exclusiva** (usada também no contorno/indicador do soldado e marcador de mapa).
- **Pontuação Total** (ordena o placar e destaca o **Líder Atual** com ícone/coroa discreta).
- **Eliminações** e **Assistências**.
- **Dano Causado** (total / destaque em elites e chefes).
- **Contribuição Defensiva** (dano prevenido/absorvido por estruturas suas, inimigos desacelerados/controlados em defesa do CORE, reparos úteis).
- **Estruturas Construídas** e **Estruturas Reparadas**.

### 9.2. Fontes de Pontuação e Regras Anti-Farming (Valores em `TBD`)

| Ação Pontuada | Peso | Regra Anti-Exploit / Anti-Farming |
| :--- | :---: | :--- |
| Eliminação de inimigo | `TBD` | Proporcional à categoria do inimigo. |
| Assistência em eliminação | `TBD` | Exige dano mínimo (`TBD`%) ou efeito de controle recente (`TBD` s) antes do abate. |
| Dano em Elites / Chefes | `TBD` | Contabilizado por dano real causado à barra de vida/escudo válido. |
| Construção útil de estrutura | `TBD` | Pontuação completa apenas quando a estrutura permanece ativa em combate ou causa dano/bloqueio (construir e desmontar em sequência não gera pontos). |
| Reparo de estruturas / CORE | `TBD` | Pontua proporcionalmente ao **HP real restaurado de dano sofrido em combate** (sem dano autoinfligido). |
| Reviver aliado | `TBD` | Cooldown anti-abuso e somente quando queda ocorreu por dano hostil. |
| Concluir objetivo secundário | `TBD` | Bônus para participantes próximos ou que interagiram com o objetivo. |

**Filosofia:** Nenhum jogador perde pontos porque outro coletou recursos ou construiu; não existe fogo amigo destrutivo contra estruturas aliadas para farmar reparos.

---

## 10. Inimigos e Inteligência Artificial

### 10.1. Categorias de Inimigos (Valores em `TBD`)

| Categoria | Vida | Velocidade | Dano | Alcance | Papel Tático / Comportamento |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Horda** | Baixa (`TBD`) | Média (`TBD`) | Baixo (`TBD`) | Corpo a corpo | Avanço em massa para saturar torretas de alvo único. |
| **Corredores** | Baixa-Média (`TBD`) | Muito Alta (`TBD`) | Médio (`TBD`) | Corpo a corpo | Buscam brechas para alcançar o CORE ou flanquear jogadores isolados. |
| **Brutamontes** | Muito Alta (`TBD`) | Lenta (`TBD`) | Muito Alto vs. Estruturas (`TBD`) | Corpo a corpo | Rompem barreiras e destroem torretas que bloqueiam ou ameaçam a rota. |
| **Artilheiros** | Média (`TBD`) | Média-Baixa (`TBD`) | Alto (`TBD`) | Longo (`TBD`) | Mantêm distância, usam cobertura e pressionam jogadores e torretas à distância. |
| **Unidades de Suporte** | Média (`TBD`) | Média (`TBD`) | Baixo (`TBD`) | Médio (`TBD`) | Aplicam escudos/cura em aliados próximos ou interferem temporariamente em torretas (`TBD`). |
| **Chefes** | Massiva (`TBD`) | Variável (`TBD`) | Muito Alto (`TBD`) | Misto | Múltiplas fases, ataques telegrafados em área, exigem foco coordenado da equipe. |

### 10.2. Arquitetura Conceitual da IA de Seleção de Alvos
A IA **não** persegue cegamente o alvo mais próximo. Cada unidade executa periodicamente (em intervalos escalonados `TBD` s para preservar performance) uma **avaliação ponderada de utilidade** sobre alvos candidatos dentro de seu raio sensorial ou conhecimento global (no caso do CORE):

$$\text{Score(Alvo)} = w_{\text{cat}} \cdot \text{PrioridadeBase} + w_{\text{dist}} \cdot f(\text{Distância}) + w_{\text{los}} \cdot \text{LinhaVisão} + w_{\text{ameaça}} \cdot \text{AmeaçaRecebida} - w_{\text{res}} \cdot \text{CustoDesvio}$$

**Matriz de Prioridades por Categoria:**

| Categoria do Inimigo | 1ª Prioridade | 2ª Prioridade | 3ª Prioridade | Comportamento de Contorno |
| :--- | :--- | :--- | :--- | :--- |
| **Horda** | CORE / Estrutura imediata na rota | Jogador próximo | Barreiras | Segue fluxo principal; ataca bloqueios se congestionado. |
| **Corredores** | CORE | Jogador isolado / vulnerável | Contornar torretas | Evita áreas de alta concentração se houver rota lateral livre. |
| **Brutamontes** | Barreiras e Torretas na rota | CORE | Jogadores próximos | Não contorna defesas fortes — esmaga a linha defensiva. |
| **Artilheiros** | Jogadores expostos | Torretas de alto alcance | CORE | Busca linha de visão limpa mantendo distância segura. |
| **Unidades de Suporte** | Seguir grupos de Brutamontes/Horda | Desabilitar/atrasar torreta prioritária | Jogador que os ataca | Ficam atrás da linha de frente inimiga. |
| **Chefes** | Alvo de maior ameaça / CORE | Estruturas de grande impacto | Jogadores próximos | Alterna padrões de ataque conforme fase de vida (`TBD`%). |

---

## 11. Sistema Roguelike de Cartas e Sinergias

### 11.1. Estrutura e Escolha
- Ao final de ondas determinadas (ou conclusão de objetivos secundários), cada jogador recebe **3 opções de cartas** e escolhe **1** (`DEC-007`).
- As cartas possuem **Tags de Sinergia** (ex.: `eletrico`, `fogo`, `gelo`, `perfuracao`, `explosivo`, `torreta`, `reparo`, `mobilidade`) que permitem combinações transformadoras além de simples "+X% de dano".

### 11.2. Categorias e Raridades

| Categoria | Foco das Modificações |
| :--- | :--- |
| **Cartas de Armas** | Mudam projéteis e comportamento (munição incendiária, perfuração, multishot, explosões secundárias, arcos elétricos, recarga especial). |
| **Cartas de Torretas** | Alteram alcance, cadência, munição elemental, resistência, prioridade inteligente e reações entre torretas. |
| **Cartas de Personagem** | Velocidade, resistência, cargas de dash, eficiência de reparo, cooldown/efeito de equipamentos. |
| **Cartas de Equipe** | Bônus globais ao CORE (`OUTPOST SHIELD`), ganho de sucatas, eficiência coletiva das estruturas. |
| **Cartas Lendárias** | Alteram regras centrais da build (ex.: disparos do jogador sobrecarregam torretas atingidas; abates eletrificados disparam arcos do CORE). |

**Raridades:** Comum, Incomum, Rara, Épica, Lendária — pesos de sorteio por onda marcados como `TBD`.

### 11.3. Exemplos de Sinergias Planejadas
1. **Build Condutiva (Elétrica):** Torreta Tesla propaga choques -> Arma do jogador aplica estado *Eletrificado* -> Carta de sinergia faz inimigos eletrificados receberem dano crítico adicional de todas as torretas (`TBD`%).
2. **Build Criotérmica (Controle + Explosão):** Torreta de Congelamento retarda hordas -> Arma incendiária ou explosiva causa **Choque Térmico** em alvos congelados, gerando explosão em área (`TBD`).
3. **Build Engenheiro de Linha de Frente:** Carta aumenta velocidade de reparo e aplica sobrecarga automática ao concluir um reparo -> Equipamento de drone replica parte do reparo para estruturas vizinhas (`TBD`).

### 11.4. Modelo de Dados de Carta (`CardData`)
Campos previstos: `id`, `nome`, `descricao`, `categoria`, `raridade`, `tags_sinergia`, `modificadores` (lista modular de efeitos/comportamentos), `prerequisitos_tags`, `max_acumulos` (`TBD`), `peso_base` (`TBD`).

---

## 12. Progressão (Intra-Partida vs. Meta-Progressão)

- **Intra-Partida (Temporária / Resetada a cada missão):** Cartas escolhidas, sucatas acumuladas, estruturas construídas/aprimoradas e equipamentos comprados naquela partida.
- **Entre Partidas (Permanente):**
  - Desbloqueios **horizontais** de variedade: novas cartas adicionadas ao baralho/pool possível, novas armas base alternativas, novas estruturas desbloqueadas para seleção pré-missão, cosméticos e novos mapas/dificuldades.
  - **Regra de Equilíbrio:** A progressão permanente **não deve criar vantagem numérica exagerada** que torne jogadores iniciantes inúteis ao lado de veteranos; um iniciante precisa ser capaz de cooperar e competir em igualdade tática.

---

## 13. Multiplayer (1 a 4 Jogadores)

### 13.1. Escalonamento de 1 a 4 Jogadores
O diretor de ondas e a economia ajustam quantidade/resistência dos inimigos e recompensas conforme o número de participantes ativos (`1`, `2`, `3` ou `4` — curva de escalonamento `TBD`), garantindo viabilidade tanto solo quanto em esquadrão completo.

### 13.2. Arquitetura e Autoridade (`DEC-006`)
| Aspecto | Host Autoritativo (Listen Server) [RECOMENDADO] | Servidor Dedicado Separado |
| :--- | :--- | :--- |
| **Infraestrutura** | Zero infraestrutura externa obrigatória no protótipo; um dos 4 jogadores hospeda a partida. | Exige executável/serviço dedicado separado desde cedo. |
| **Segurança / Validação** | O Host é a fonte única de verdade para sucatas, construção, dano, IA, ondas, cartas e pontuação. | Mesma segurança, isolada do cliente do host. |
| **Evolução Futura** | Se o código de simulação for separado da UI/câmera local, pode rodar em modo *headless* como servidor dedicado no futuro sem reescrever o gameplay. | Já nasce separado, mas adiciona atrito de teste na Etapa 3. |

### 13.3. Matriz de Sincronização Obrigatória
| Sistema / Estado | Autoridade | Estratégia de Sincronização |
| :--- | :--- | :--- |
| Movimentação e mira do jogador | Cliente envia input/estado validado pelo Host | Interpolação remota suave; predição local responsiva para o dono. |
| Vida, estado abatido e equipamentos | Host | Replicação de estado + eventos confiáveis para efeitos. |
| Inimigos e IA | Host | IA roda exclusivamente no Host; clientes recebem transform/estado de animação. |
| Projéteis relevantes e explosões | Host (validação) | Spawn sincronizado por semente/RPC leve; dano calculado só no Host. |
| Construção, reparo e torretas | Host | Cliente solicita ação -> Host valida custo/espaço/rota -> replica estrutura. |
| Sucatas, cartas e placar | Host | Banco centralizado no Host; atualizações confiáveis para HUD dos clientes. |
| CORE (Shield/Hull) e Ondas | Host | Estado replicado em tempo real e transições por RPC confiável. |

### 13.4. Prevenção de Fraudes e Concorrência
- Clientes nunca debitam sucatas nem instanciam estruturas diretamente.
- Compras/construções simultâneas passam por fila atômica no Host: se dois jogadores clicarem ao mesmo tempo com saldo para apenas 1 estrutura, apenas a primeira requisição válida é aprovada.
- Pontuação é calculada exclusivamente no Host a partir de eventos validados de dano/reparo/abate.

### 13.5. Plano de Validação Multiplayer (Obrigatório desde a Etapa 3)
Casos de teste exigidos antes de considerar o multiplayer estável:
1. Sessão com 4 jogadores simultâneos conectados.
2. Jogadores espalhados em quadrantes opostos do mapa.
3. Combate intenso com alta contagem de inimigos e projéteis.
4. Compras simultâneas de equipamentos/cartas.
5. Tentativa de construções concorrentes no mesmo ponto ou excedendo saldo.
6. Eliminação simultânea de inimigos e atribuição correta de abates/assistências.
7. Atualização consistente do placar em todos os clientes.
8. Queda abrupta de conexão de um cliente (limpeza limpa sem travar partida).
9. Reconexão de jogador (quando suportada) recuperando estado do CORE, estruturas e placar.
10. Encerramento sincronizado da partida (vitória e derrota).
11. Consistência exata do `OUTPOST SHIELD` e `CORE HULL` em todas as telas.

---

## 14. Mapas, Rotas e Coberturas

### 14.1. Princípios de Design de Mapas
- **Escala Ampla:** O mapa deve impedir que os 4 jogadores fiquem parados junto ao CORE a partida inteira. Devem existir regiões periféricas que exijam deslocamento, controle antecipado e rotação.
- **Zonas Obrigatórias do Layout:**
  - Posição estratégica do CORE (com múltiplas frentes de aproximação, não um corredor único trivial).
  - Múltiplas rotas de acesso inimigas (principais e secundárias/flanco).
  - Áreas abertas (favorecem artilharia e mobilidade) e corredores estreitos (favorecem *chokepoints*, minas e lança-chamas).
  - Pontos de cobertura distribuídos taticamente.
  - Áreas externas de interesse / coleta de recursos ou objetivos secundários (incentivam sair da base entre e durante ondas).
  - Locais estratégicos elevados ou cruzamentos para posicionamento de torretas.
  - Regiões intencionalmente difíceis de defender (alto risco / alta recompensa).

### 14.2. Coberturas Ativas (Sem Cover-Lock)
- Rochas, barricadas metálicas, veículos abandonados, muros parcialmente destruídos e estruturas industriais bloqueiam **projéteis e linha de visão**, permitindo ao jogador esquivar, recarregar ou flanquear sem ficar "grudado" em um sistema rígido de *cover shooter*.
- Elementos selecionados podem ser **destrutíveis** (especialmente por Brutamontes/explosivos), alterando a geografia defensiva ao longo da partida.

### 14.3. Expansibilidade
Mapas serão cenas modulares conectadas a um recurso `MapData` (pontos de spawn, zonas proibidas, malha de navegação, curvas de onda e metas da missão), permitindo novos biomas e layouts na Etapa 6 sem reescrever a lógica de ondas ou construção.

---

## 15. Interface, HUD e Feedback Visual

### 15.1. Organização do HUD
- **HUD Superior:**
  - Barra e estado do `OUTPOST SHIELD` + barra de `CORE HULL` com destaque imediato de status.
  - Barra de vida e escudo/stamina de dash do jogador local.
  - Fase atual (Preparação, Onda, Reorganização, Cerco Final), número da onda, inimigos restantes e pontuação da equipe.
- **Painel de Recursos:** Saldo de Sucatas bem legível + notificação rápida de entradas/gastos recentes.
- **Barra Inferior:** Slots de construção (torretas, minas, barreiras), slots de equipamentos/habilidades ativos e acesso rápido a aprimoramentos/cartas com atalhos claros (`1`, `2`, `3`..., `Q`, `E`, `Tab` — configuráveis futuramente).
- **Placar Individual (`Tab` ou compacto):** Painel retrátil/transparente com todos os campos da Seção 9.1 e destaque imediato para o líder.

### 15.2. Indicadores de Feedback Obrigatórios
1. **CORE sob ataque:** Pulso na barra do CORE + seta direcional da origem do ataque + alerta sonoro.
2. **Estrutura sendo destruída / crítica:** Ícone de alerta no mundo + aviso discreto lateral.
3. **Jogador recebendo dano:** Vinheta direcional sutil + flash no personagem.
4. **Recurso coletado:** Texto flutuante (`+X SUCATAS`) + pulso no contador do HUD.
5. **Construção concluída:** Efeito de materialização no solo + som mecânico de travamento.
6. **Carta adquirida:** Banner breve/feedback visual ao confirmar escolha.
7. **Chefe chegando:** Aviso central dramático (*CERCO FINAL / CHEFE DETECTADO*) + trilha/efeito sonoro dedicado.
8. **Integridade crítica do CORE:** Alerta persistente claro sem obstruir a mira no centro da tela.

> **Regra de Desenvolvimento de UI:** Toda a interface deve estar 100% legível e funcional em *wireframe/estilo limpo* antes de receber animações decorativas.

---

## 16. Direção Artística e Áudio

> [!WARNING]
> **Nota sobre a Imagem de Referência (Seção 1.3):** A imagem mencionada no prompt original não estava anexada na solicitação nem presente no workspace (`DEC-012`). As diretrizes abaixo baseiam-se exclusivamente na descrição textual das Seções 1.3 e 15 e serão refinadas caso a referência visual seja enviada.

- **Estilo Visual:** Ficção científica estilizada (*stylized sci-fi*), ambientação inicial em terreno árido/desértico industrializado com variações de relevo, ruínas tecnológicas e instalações de defesa.
- **Hierarquia e Silhuetas:** Cada categoria de inimigo, estrutura defensiva e jogador deve ser distinguível em fração de segundo apenas pela silhueta, animação e código de cor, mesmo sob combate intenso.
- **Disciplina de Efeitos:** Iluminação consistente, sombras legíveis e explosões impactantes, porém **proibindo excesso de Bloom, fumaça densa ou partículas opacas** que ocultem personagens, projéteis inimigos ou o solo de construção.
- **Design Sonoro:** Feedback tátil claro para disparos por categoria de arma, impactos em escudo vs. casco metálico, alertas espaciais de ameaça e confirmações mecânicas de construção/reparo.

---

## 17. Condições de Vitória, Derrota e Tela Pós-Partida

- **Condição de Vitória:** Sobreviver a todas as ondas programadas e eliminar o Cerco Final / Chefe mantendo `CORE HULL > 0`.
- **Condição de Derrota:** `CORE HULL == 0` em qualquer momento da partida (ou wipe total sem possibilidade de retorno conforme definido em `DEC-005`).
- **Relatório Pós-Partida:**
  - Resultado (Vitória / Derrota) e tempo total de missão.
  - Placar individual completo (Pontuação, Eliminações, Assistências, Dano, Contribuição Defensiva, Construções, Reparos).
  - Estatísticas consolidadas da equipe (total de sucatas coletadas/gastas, dano total causado e recebido, integridade restante do CORE).
  - Recompensas de progressão permanente obtidas.

---

## 18. Resumo das Decisões de Design Recomendadas para Aprovação

As decisões abaixo orientam diretamente a **Etapa 2 (Arquitetura e Estrutura do Projeto)** e estão detalhadas com alternativas em [CHANGELOG_DECISOES.md](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/docs/CHANGELOG_DECISOES.md):

| ID | Decisão Recomendada | Principal Impacto no Projeto |
| :--- | :--- | :--- |
| **DEC-001** | Definir versão exata da Godot 4.x e renderer (Forward+ vs. Mobile) | Garante compatibilidade estrita de APIs (Regra 2) e pipeline gráfico. |
| **DEC-002** | Câmera individual por jogador (Online/LAN) como foco primário | Permite mapas grandes e independência total de movimentação para 4 jogadores. |
| **DEC-003** | Economia Compartilhada (Modelo B) + Placar Individual separado | Elimina disputa egoísta por abates/recursos e favorece cooperação real. |
| **DEC-004** | `OUTPOST SHIELD` absorve 100% e regenera após pausa; `CORE HULL` exige reparo | Cria urgência clara quando o escudo cai e recompensa defesa proativa. |
| **DEC-005** | Estado *Downed* com revive cooperativo + respawn temporizado | Evita eliminação frustrante precoce e premia resgates em equipe. |
| **DEC-006** | Host Autoritativo (Listen Server) preparado para headless futuro | Viabiliza multiplayer seguro de 4 jogadores já na Etapa 3 sem servidor externo. |
| **DEC-007** | Escolha de cartas simultânea entre ondas com timer + *Pronto* | Mantém o ritmo cooperativo fluido sem travar a partida por 1 jogador. |
| **DEC-008** | Etapa 4: Metralhadora, Canhão, Congelamento e Barreira | Máxima diversidade tática (DPS, anti-tank, controle e rota) com 4 estruturas. |
| **DEC-009** | Etapa 4: Fuzil de Assalto, Plasma/Elétrico, Lança-granadas/Chamas e Precisão | Cobre curta, média e longa distância além de sinergias elementais. |
| **DEC-010** | Limite de Dash fixo + 2 slots de equipamentos ativos | Mantém interface limpa e decisões claras de build. |
| **DEC-011** | Bloqueio preventivo na construção caso feche 100% das rotas ao CORE | Evita exploits de pathfinding mantendo o desafio tático de *chokepoints*. |
| **DEC-012** | Envio da imagem de referência (Seção 1.3) ou validação da base textual | Alinha expectativas visuais antes do protótipo e direção de arte. |
