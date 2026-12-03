# Game Design Document (GDD) — Versão 0.2 (Vigente)
**Projeto:** Frontline  
**Gênero:** Ação Cooperativa / Twin-Stick Shooter / Tower Defense / Roguelike de Cartas  
**Plataforma Alvo:** PC (Teclado+Mouse e Controle/Joystick)  
**Engine Recomendada:** Godot 4.7.2 Stable (`Forward+` + `Jolt Physics` — ver `DEC-001`)  
**Jogadores:** 1 a 4 jogadores (Online/LAN com câmera individual, economia individual e placar individual)  
**Status do Documento:** Versão 0.2 — Consolidado após aprovação de `DEC-002` a `DEC-012` e recomendação de `DEC-001` (substitui [01_gdd_v0.1.md](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/docs/01_gdd_v0.1.md) como referência vigente).

> [!IMPORTANT]
> Todos os valores numéricos de balanceamento (HP, dano, custos, cooldowns, duração de ondas, probabilidades de cartas e pontuações) estão marcados como **`TBD`** (*To Be Defined*) até a etapa de prototipagem e balanceamento prático.

---

## 1. Visão Geral

### 1.1. Conceito
**Projeto Frontline** é um jogo cooperativo de ação para PC (1 a 4 jogadores) em câmera 3D elevada (top-down / isométrica moderada), que combina combate direto de **twin-stick shooter** com posicionamento estratégico de **tower defense** e construção dinâmica de builds via **roguelike de cartas**.

Em **mapas extensos que exigem locomoção constante e inteligência de posicionamento**, os jogadores defendem uma instalação central (**CORE**) contra hordas crescentes. Cada jogador gerencia sua própria economia individual de sucatas para construir estruturas, comprar equipamentos e evoluir seu estilo, cooperando em campo aberto para conter múltiplas frentes, reparar o CORE manualmente e sobreviver até o Cerco Final.

### 1.2. Pilares Fundamentais do Gameplay
1. **Participação Ativa:** As torretas sustentam setores e criam sinergias, mas não substituem o combate direto; o jogador atira, se esquiva, flanqueia, repara e opera defesas constantemente.
2. **Defesa Estratégica:** Posicionamento inteligente em gargalos e rotas de ataque decide a sobrevivência; construções aleatórias são superadas pela diversidade de inimigos.
3. **Mobilidade e Posicionamento em Mapa Extenso:** O cenário amplo impede defesa estática ao redor do CORE, exigindo rotação contínua, uso de coberturas e resposta rápida a múltiplos vetores de ataque.
4. **Construção de Builds (Roguelike):** Cartas, armas e estruturas geram combinações e sinergias distintas dentro de cada partida.
5. **Cooperação com Competição Individual:** Todos vencem ou perdem juntos, enquanto economia individual (`DEC-003`) e placar individual premiam mérito, combate, defesa e suporte sem incentivar sabotagem.

### 1.3. Referências de Design (Exclusivamente Mecânicas e Direção)
- **Helldivers 1 (`DEC-012`):** Referência principal de direção visual e leitura tática (câmera elevada, estética militar sci-fi limpa, terreno planetário amplo, traçantes, explosões legíveis e pressão constante de hordas), sem copiar IP, modelos ou UI.
- **Ratchet & Clank: Full Frontal Assault:** Integração dinâmica entre ação direta e instalação/manutenção de estruturas defensivas.
- **Deadzone: Rogue:** Armas variadas, equipamentos e progressão roguelike intra-partida.
- **Tower Defense Tradicional:** Gestão econômica de recursos, cobertura de rotas, criação de *chokepoints* e sinergias entre torretas.

---

## 2. Objetivos da Partida e o CORE

### 2.1. Função do CORE
O **CORE** é o objetivo central da missão. Se sua integridade física (`CORE HULL`) atingir zero, a partida termina **imediatamente em derrota para todos os jogadores**.

### 2.2. Camadas de Proteção (`DEC-004` — Aprovada)
1. **`OUTPOST SHIELD` (Escudo Externo):**
   - Absorve 100% do dano recebido enquanto ativo (salvo ataques específicos anti-escudo definidos futuramente como `TBD`).
   - Regenera automaticamente após um intervalo sem o CORE sofrer dano (`TBD` s); se zerado, entra em janela de reinicialização (`TBD` s) antes de iniciar recarga.
2. **`CORE HULL` (Integridade Física):**
   - **Não possui regeneração passiva.**
   - Quando danificado, exige **reparo manual em campo** realizado pelos jogadores (ou ferramentas/cartas específicas de reparo, `TBD`).

### 2.3. Estados Visuais, Sonoros e de HUD do CORE
| Estado | Gatilho | Leitura Visual no Mundo | Feedback no HUD e Áudio |
| :--- | :--- | :--- | :--- |
| **Operacional** | `OUTPOST SHIELD` > `TBD`% e sem dano recente | Domo energético estável (ciano), núcleo pulsante suave. | Barras estáveis; áudio ambiente tecnológico constante. |
| **Sob Ataque** | Recebeu dano nos últimos `TBD` s | Ondulações no ponto de impacto do escudo; faíscas. | Pulso na barra do CORE + marcador direcional na borda da tela + alerta tático leve. |
| **Escudo Comprometido** | `OUTPOST SHIELD` == 0 (ou abaixo de `TBD`%) | Domo externo desligado/estilhaçado; descargas no casco. | Barra de escudo em alerta/recarga; aviso sonoro de quebra de escudo. |
| **Integridade Crítica** | `CORE HULL` <= `TBD`% | Fumaça escura, faíscas, iluminação vermelha intermitente. | Ícone/barra do CORE pulsando em vermelho + sirene intermitente moderada. |
| **Destruída** | `CORE HULL` == 0 | Sobrecarga visual, colapso do núcleo e onda de choque. | Explosão sonora marcante e transição para Tela de Derrota. |

---

## 3. Loop de Gameplay e Estrutura das Partidas

### 3.1. Micro-Loop Momento a Momento
1. Ler ameaças, rotas ativas e distância até pontos vulneráveis do mapa extenso.
2. Deslocar-se taticamente usando coberturas, mirar e combater inimigos diretamente.
3. Obter sucatas individuais por abates, assistências, reparos e pontos do mapa.
4. Construir, reparar manualmente (CORE e estruturas), reabastecer ou sobrecarregar defesas.
5. Resgatar aliados abatidos e reposicionar-se para o próximo vetor de ataque.

### 3.2. Macro-Loop (7 Fases da Partida — Modo Horda)
| Fase | Nome | Objetivo Principal | Gatilho de Transição / Duração |
| :---: | :--- | :--- | :--- |
| **1** | **Preparação** | Desembarque, reconhecimento das rotas extensas, coleta inicial e primeiras defesas. | Timer inicial (`TBD` s) ou confirmação de *Pronto*. |
| **2** | **Onda de Inimigos** | Conter as hordas defendendo o CORE, estruturas e equipe em múltiplas frentes. | Todos os inimigos da onda eliminados. |
| **3** | **Recompensas** | Respawn de jogadores mortos na onda (`DEC-005`), bônus de onda e seleção simultânea de 1 de 3 cartas (`DEC-007`). | Todos escolherem ou fim do timer (`TBD` s). |
| **4** | **Reorganização** | Reparo manual do `CORE HULL` e estruturas, compras individuais e reposicionamento. | Timer de intervalo (`TBD` s) ou *Pronto*. |
| **5** | **Intensificação** | Ondas intermediárias/avançadas com inimigos mais perigosos e ataques simultâneos em setores opostos. | Progressão por índice de onda (`TBD` ondas totais). |
| **6** | **Cerco Final** | Onda climática com Chefe(s) e pressão máxima em múltiplas frentes. | Derrota do Chefe e limpeza dos remanescentes. |
| **7** | **Resultado** | Exibição de Vitória ou Derrota, placar individual completo e recompensas permanentes. | Retorno ao lobby ou nova partida. |

---

## 4. Movimentação, Controles e Câmera

### 4.1. Movimentação e Suporte Duplo (Teclado+Mouse e Controle/Joystick — `DEC-010`)
- **Movimento livre em 8 direções** desacoplado da mira (WASD ou Analógico Esquerdo).
- **Mira independente em 360°:**
  - *Teclado + Mouse:* raycast do cursor no plano horizontal da arma.
  - *Controle / Joystick:* vetor do Analógico Direito com *deadzone* configurável e suavização angular (mantendo última direção válida quando solto ou mirando ao atirar).
- **Disparo e Recarga independentes** do sentido de locomoção.
- **Esquiva / Dash:** impulso rápido com tempo de recarga (`TBD` s) e breve janela de evasão (`TBD` s).
- **Interação Contextual:** botão único para reparar CORE/estruturas, sobrecarregar torreta, coletar recursos ou reanimar aliado abatido.
- **Detecção Dinâmica de Dispositivo:** O HUD e os prompts de atalho atualizam automaticamente entre ícones de Teclado/Mouse e Controle/Joystick conforme a última entrada utilizada.

### 4.2. Câmera Individual Cooperativa (`DEC-002` — Aprovada)
- **Modelo Definido:** **Câmera individual por jogador** em partidas **Online / LAN** (1 a 4 jogadores). Co-op local em tela única ou split-screen está fora do escopo inicial.
- **Perspectiva:** Câmera 3D elevada (top-down / isométrica moderada, ângulo e altura inspirados na leitura tática de *Helldivers 1*, valores `TBD`), acompanhando suavemente o soldado local com leve *look-ahead* na direção da mira.
- **Legibilidade em Mapa Extenso:**
  - *Oclusão/Silhueta:* Quando obstáculos altos ficarem entre a câmera e personagens/inimigos, aplicar transparência ou silhueta via *stencil/shader* para nunca ocultar o combate.
  - *Indicadores Periféricos:* Setas direcionais na borda da tela indicando posição/estado de aliados fora da câmera e direção de ataques ao CORE ou setores críticos.

---

## 5. Personagens, Combate e Especializações Emergentes

### 5.1. Especializações Sem Classes Fixas
Não há trava de classe no lobby. As funções emergem das escolhas de armas, equipamentos e cartas durante a partida: **Engenheiro**, **Assalto**, **Artilheiro** e **Técnico**.

### 5.2. Equipamentos e Slots (`DEC-010` — Aprovada)
- **Capacidade Simultânea:** **Esquiva/Dash fixo + 2 slots de equipamentos ativos** + botão de interação contextual.
- **Catálogo Previsto:** Granadas (fragmentação, PEM, criogênica), Escudo temporário portátil, Drones (ataque ou reparo), Kit de reparo rápido de campo, Dispositivo de suporte (munição/escudo), Propulsores/Jetpack e Minas portáteis.

### 5.3. Estado Abatido, Revive e Morte em Modo Horda (`DEC-005` — Aprovada)
1. **Abatido (*Downed*):** Ao zerar a vida, o soldado cai incapacitado e inicia um **temporizador de sangramento/revive (`TBD` s)**. Enquanto o timer estiver ativo, qualquer aliado pode aproximar-se e segurar o botão de interação para reanimá-lo.
2. **Morte até o Próximo Round (Modo Horda):** Se o temporizador expirar antes do resgate, **o jogador morre na onda atual** e entra em **modo espectador** acompanhando os aliados vivos, retornando automaticamente no início do próximo round/onda (Fase 3/4).
3. **Regra de *Wipe* Total da Equipe (`DEC-005`):**
   - Quando **todos os jogadores morrem / ficam sem nenhum soldado ativo (`ALIVE`)** durante a partida, ocorre **derrota imediata para toda a equipe**.

---

## 6. Sistema Modular de Armas (`DEC-009` — Aprovada)

- **Etapa 3 (Vertical Slice):** **Fuzil de Assalto**.
- **Etapa 4 (Expansão):** **Fuzil de Assalto**, **Rifle de Plasma ou Disparador Elétrico**, **Lança-granadas ou Lança-chamas** e **Rifle de Precisão**.

| Arma | Categoria | Tipo de Disparo | Alcance | Cadência | Dano Base | Munição / Recarga | Papel Tático Principal |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **Fuzil de Assalto** | Convencional | Projétil rápido | Médio (`TBD`) | Alta (`TBD`) | Médio (`TBD`) | Carregador (`TBD`) | Versátil para combate contínuo em movimento. |
| **Submetralhadora** | Convencional | Projétil rápido | Curto-Médio (`TBD`) | Muito Alta (`TBD`) | Baixo (`TBD`) | Carregador (`TBD`) | Alta mobilidade contra Corredores e Horda. |
| **Rifle de Precisão** | Convencional | Alta veloc. / Hitscan | Longo (`TBD`) | Baixa (`TBD`) | Muito Alto (`TBD`) | Carregador (`TBD`) | Abate cirúrgico de Artilheiros e Suportes à distância. |
| **Metralhadora Pesada** | Pesada | Rajada contínua | Médio (`TBD`) | Muito Alta (`TBD`) | Médio-Alto (`TBD`) | Cinto / Calor (`TBD`) | Supressão sustentada de grandes hordas. |
| **Lança-foguetes** | Pesada | Projétil explosivo | Longo (`TBD`) | Muito Baixa (`TBD`) | Alto AoE (`TBD`) | Baixa (`TBD`) | Quebrar blindagem de Brutamontes e grupos densos. |
| **Canhão Explosivo** | Pesada | Projétil pesado | Médio-Longo (`TBD`) | Baixa (`TBD`) | Alto AoE (`TBD`) | Carregador (`TBD`) | Controle pesado de corredores. |
| **Rifle de Plasma** | Energia | Projétil energético | Médio (`TBD`) | Média (`TBD`) | Médio-Alto (`TBD`) | Bateria / Calor (`TBD`) | Efetivo contra alvos resistentes e escudos. |
| **Laser** | Energia | Feixe contínuo | Médio-Longo (`TBD`) | Contínua (`TBD`) | Escalável (`TBD`) | Bateria / Calor (`TBD`) | Dano focado contínuo em alvos prioritários. |
| **Disparador Elétrico** | Energia | Arco em cadeia | Curto-Médio (`TBD`) | Média (`TBD`) | Médio + Cadeia (`TBD`) | Bateria (`TBD`) | Controle de grupos e base de sinergias elétricas. |
| **Lança-chamas** | Especial | Cone contínuo | Curto (`TBD`) | Contínua (`TBD`) | Contínuo + Queima (`TBD`) | Tanque (`TBD`) | Limpeza próxima e dano contínuo em hordas. |
| **Lança-granadas** | Especial | Granada em parábola | Médio (`TBD`) | Baixa (`TBD`) | Alto AoE (`TBD`) | Tambor (`TBD`) | Atingir inimigos atrás de coberturas. |
| **Arma Criogênica** | Especial | Jato / Projétil frio | Curto-Médio (`TBD`) | Média-Alta (`TBD`) | Baixo + Lentidão (`TBD`) | Tanque (`TBD`) | Reduzir avanço e preparar combos. |

---

## 7. Construção e Estruturas Defensivas (`DEC-008` e `DEC-011` — Aprovadas)

### 7.1. Regras de Posicionamento e Anti-Bloqueio
- Pré-visualização holográfica mostrando raio de ação e estado válido/inválido em tempo real.
- O **Host** valida autoritativamente antes de cobrar sucatas individuais e instanciar:
  1. Sem sobreposição com estruturas, obstáculos ou entidades.
  2. Dentro dos limites e fora de áreas proibidas (spawns e perímetro de colisão do CORE).
  3. **Anti-Bloqueio (`DEC-011`):** Bloqueio preventivo caso a estrutura feche 100% de todas as rotas navegáveis entre qualquer ponto de spawn inimigo e o CORE.

### 7.2. Interação Ativa com Estruturas
- **Reparo Manual** (estruturas e `CORE HULL`), **Reabastecimento/Eficiência**, **Sobrecarga Temporária**, **Controle Manual opcional** em torretas compatíveis, **Aprimoramentos** e **Prioridade de Alvos**.
- **Regra Cooperativa em Economia Individual:** Embora cada estrutura seja paga pela carteira individual do construtor (podendo evoluir para o dono gerenciar desmontes/upgrades principais), **qualquer jogador da equipe pode reparar e auxiliar estruturas aliadas** recebendo pontuação e bônus de suporte.

### 7.3. Catálogo e Recorte Inicial
- **Etapa 3 (Vertical Slice):** **Metralhadora Automática**.
- **Etapa 4 (Expansão — `DEC-008`):** **Metralhadora Automática**, **Torreta de Canhão**, **Torreta de Congelamento** e **Barreira Defensiva**.

| Estrutura | Categoria | Custo Sucatas | Vida | Dano | Alcance | Cadência | Função Tática |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Metralhadora Automática** | Torreta | `TBD` | `TBD` | Médio (`TBD`) | Médio (`TBD`) | Alta (`TBD`) | Cobertura versátil contra Horda e Corredores. |
| **Torreta de Canhão** | Torreta | `TBD` | `TBD` | Muito Alto (`TBD`) | Longo (`TBD`) | Baixa (`TBD`) | Dano pesado contra Brutamontes e Chefes. |
| **Torreta de Congelamento** | Controle | `TBD` | `TBD` | Baixo (`TBD`) | Curto-Médio (`TBD`) | Contínua/Pulso (`TBD`) | Desacelera avanços em massa (`TBD`%). |
| **Barreira Defensiva** | Fortificação | `TBD` | Muito Alta (`TBD`) | 0 | N/A | N/A | Canaliza rotas sem fechá-las 100%; serve de cobertura. |
| **Torreta Tesla** | Torreta | `TBD` | `TBD` | Médio (`TBD`) | Curto-Médio (`TBD`) | Média (`TBD`) | Arcos elétricos em grupos agrupados. |
| **Lança-chamas (Torreta)** | Torreta | `TBD` | `TBD` | Contínuo (`TBD`) | Curto (`TBD`) | Contínua (`TBD`) | Queima contínua em gargalos estreitos. |
| **Morteiro** | Artilharia | `TBD` | `TBD` | Alto AoE (`TBD`) | Muito Longo (`TBD`) | Muito Baixa (`TBD`) | Disparo em área por cima de obstáculos. |
| **Mina de Proximidade** | Armadilha | `TBD` | `TBD` | Alto AoE (`TBD`) | Gatilho curto (`TBD`) | Uso único (`TBD`) | Explosão tática em rotas de flanco. |
| **Gerador de Escudo** | Suporte | `TBD` | `TBD` | 0 | Raio local (`TBD`) | Contínuo (`TBD`) | Protege aliados e estruturas dentro da área. |

---

## 8. Economia de Sucatas (`DEC-003` — Economia Individual Aprovada)

### 8.1. Modelo Econômico: Economia Individual com Placar Individual
Cada jogador possui sua **própria carteira de sucatas** gerenciada autoritativamente pelo Host (`peer_id -> saldo`). As sucatas são utilizadas individualmente para construir defesas, aprimorar estruturas, comprar equipamentos táticos e realizar modificações.

### 8.2. Regras de Obtenção e Salvaguardas Anti-Toxicidade
Para que a economia individual **não gere briga por *last-hit* nem puna jogadores focados em reparo/controle/suporte**:
1. **Abate + Participação/Assistência:** Ao eliminar um inimigo, a recompensa em sucatas premia o autor do abate e também concede parcela proporcional/fixa (`TBD`) a quem causou dano relevante ou aplicou controle recentemente.
2. **Recompensa por Reparo Real e Suporte:** Reparar dano sofrido no `CORE HULL` ou em estruturas aliadas e reanimar companheiros concede fluxo próprio de sucatas (`TBD`) além de pontos no placar.
3. **Bônus de Onda e Caches no Mapa:** Ao fim de cada onda, todos os participantes recebem um pagamento base de onda (`TBD`), garantindo que ninguém fique completamente travado após morrer ou focar em suporte. Caches espalhados pelo mapa extenso recompensam exploração e movimentação.
4. **Transparência e Auditoria:** Feedback visual no mundo (`+X SUCATAS`), saldo próprio em destaque no HUD e histórico auditável de ganhos/gastos por jogador.

| Fonte / Sumidouro | Tipo | Destinatário | Valor Base | Observação |
| :--- | :--- | :--- | :---: | :--- |
| Eliminação de inimigo | Entrada | Autor do abate | `TBD` | Escalona por categoria/perigo do inimigo. |
| Assistência / Controle | Entrada | Aliados participantes | `TBD` | Evita frustração por *kill stealing*. |
| Reparo útil (CORE/Estrutura) / Revive | Entrada | Executor da ação | `TBD` | Valoriza estilo Engenheiro/Suporte. |
| Bônus de Onda / Coleta no Mapa | Entrada | Todos / Coletor | `TBD` | Mantém fluxo econômico mínimo e incentiva explorar. |
| Construção / Upgrade / Equipamento | Despesa | Carteira do comprador | `TBD` | Validado atomicamente pelo Host. |

---

## 9. Placar Individual e Competição Saudável

- **Campos por Jogador:** Nome/ID, Cor exclusiva, Pontuação Total (destaque discreto ao líder), Eliminações, Assistências, Dano Causado, Contribuição Defensiva, Estruturas Construídas e Estruturas Reparadas.
- **Regras Anti-Farming:** Reparo só pontua sobre dano real sofrido em combate; construção só pontua quando a estrutura participa/permanece ativa; assistência exige contribuição mínima (`TBD`% de dano ou efeito de controle); inexistência de fogo amigo destrutivo contra estruturas aliadas.

---

## 10. Inimigos e Inteligência Artificial

### 10.1. Categorias Iniciais (Valores em `TBD`)
- **Horda:** Pequenos, numerosos, pressionam torretas de alvo único.
- **Corredores:** Muito rápidos, buscam flanquear defesas e atingir o CORE ou jogadores isolados.
- **Brutamontes:** Alta resistência e dano massivo contra estruturas/barreiras.
- **Artilheiros:** Ataque à distância buscando linha de visão e cobertura contra jogadores/torretas.
- **Unidades de Suporte:** Protegem/fortalecem inimigos ou interferem em estruturas defensivas.
- **Chefes:** Alta resistência, ataques telegrafados em área e múltiplas fases no Cerco Final.

### 10.2. Seleção de Alvos por Utilidade Ponderada
A IA roda **exclusivamente no Host** em intervalos escalonados (`TBD` s), avaliando alvos candidatos (CORE, Jogadores, Torretas, Barreiras, Outras estruturas) por distância, linha de visão, categoria do inimigo, resistência do alvo, ameaça recebida e custo de desvio.

---

## 11. Sistema Roguelike de Cartas e Sinergias (`DEC-007` — Aprovada)

- **Seleção em Multiplayer:** Na Fase de Recompensas, cada jogador recebe simultaneamente **3 cartas próprias** e escolhe **1** dentro de um timer (`TBD` s) com botão *Pronto*.
- **Categorias:** Cartas de Armas, Cartas de Torretas, Cartas de Personagem, Cartas de Equipe e Cartas Lendárias.
- **Raridades:** Comum, Incomum, Rara, Épica e Lendária (pesos `TBD`).
- **Sinergias por Tags:** Cartas carregam tags (`eletrico`, `fogo`, `gelo`, `perfuracao`, `explosivo`, `torreta`, `reparo`, `mobilidade`) que desbloqueiam reações combinadas entre arma do soldado e torretas no campo.

---

## 12. Progressão (Intra-Partida vs. Permanente)

- **Intra-Partida:** Cartas, sucatas individuais, estruturas construídas e equipamentos da sessão atual.
- **Permanente (Meta-Progressão):** Desbloqueios horizontais (novas cartas no pool, armas alternativas, novas estruturas, mapas e cosméticos), sem diferenças numéricas exageradas entre iniciantes e veteranos.

---

## 13. Multiplayer (`DEC-006` — Host Autoritativo Aprovado)

- **1 a 4 Jogadores Online/LAN:** Escalonamento dinâmico de hordas e economia (`TBD`).
- **Autoridade:** **Listen Server (Host = Peer 1)** usando `ENetMultiplayerPeer`, `MultiplayerSpawner` e `MultiplayerSynchronizer`.
- **Segurança:** O Host valida exclusivamente carteiras individuais de sucatas, compras, construções (colisão e anti-bloqueio), dano, IA de inimigos/torretas, ondas, cartas e placar.
- **Independência de UI:** Scripts de simulação não dependem de câmera ou HUD locais, permitindo evolução futura para Servidor Dedicado *headless*.

---

## 14. Mapas Extensos, Rotas e Coberturas (`DEC-011` e Reforço do Usuário)

- **Escala Extensa Obrigatória:** O mapa é amplo o suficiente para que permanecer parado ao lado do CORE seja inviável ou subótimo. Os jogadores precisam **se locomover constantemente**, responder a frentes distantes, coletar recursos/objetivos periféricos e escolher inteligentemente onde posicionar estruturas limitadas.
- **Elementos Obrigatórios do Layout:** Múltiplas rotas de entrada, regiões abertas, corredores estreitos, pontos elevados/estratégicos de torretas, áreas de coleta de recursos, rotas alternativas de rotação/flanqueamento e regiões difíceis de defender.
- **Coberturas Ativas (Sem Cover-Lock):** Rochas, barricadas, veículos e estruturas industriais bloqueiam linha de visão e projéteis reais, permitindo troca tática de posição sem prender o personagem.

---

## 15. Interface, HUD e Feedback Visual

- **HUD Superior:** `OUTPOST SHIELD`, `CORE HULL`, vida/escudo/dash do jogador local, fase, onda atual, inimigos ativos e pontuação/resumo da equipe.
- **Painel de Recursos:** Carteira individual de sucatas do jogador local + indicador claro de ganhos/gastos recentes.
- **Barra Inferior:** Slots de construção (`1–4`), slots de equipamentos (`Q`/`F` ou `LB`/`RB`), dash e acesso ao menu de aprimoramentos/cartas, adaptando os ícones automaticamente entre Teclado+Mouse e Controle/Joystick.
- **Placar (`Tab` / `Back/Select`):** Consulta rápida sem poluir a tela, destacando o líder atual e todas as métricas individuais.
- **Indicadores Obrigatórios:** CORE sob ataque (com direção), estrutura destruída/crítica, dano no jogador, `+X SUCATAS`, construção concluída, carta adquirida, chefe chegando e integridade crítica do CORE.

---

## 16. Direção Artística e Áudio (`DEC-012` — Referência Helldivers 1)

- **Referência Visual:** Inspiração direta na clareza tática e atmosfera militar sci-fi de **Helldivers 1** (câmera top-down elevada, terrenos planetários amplos e variados, silhuetas fortes de soldados, mechs/torretas e hordas alienígenas/robóticas, projéteis traçantes nítidos e explosões satisfatórias), mantendo identidade visual própria e sem copiar propriedades intelectuais.
- **Legibilidade em Combate Intenso:** Controle rigoroso de bloom, fumaça e partículas para nunca ocultar personagens, cobertura ou áreas de construção.
- **Áudio:** Espacialização clara para alertas de direção, tiros distintos por arma/torreta, quebra de escudo e sirene crítica do CORE.

---

## 17. Condições de Vitória, Derrota e Tela Pós-Partida

- **Vitória:** Concluir todas as ondas e derrotar o Cerco Final / Chefe mantendo `CORE HULL > 0`.
- **Derrota:** `CORE HULL == 0` em qualquer momento **ou** *wipe* total da equipe (nenhum jogador vivo restante).
- **Relatório Pós-Partida:** Vitória/Derrota, placar individual completo, estatísticas da equipe, integridade final do CORE e recompensas permanentes.
