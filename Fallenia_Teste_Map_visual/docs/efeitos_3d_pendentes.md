# Fallenia: efeitos 3D da engine (especificação original)

> ✅ Em 27/12/2026 todos os efeitos desta lista estão feitos nos kits de Caesar, Guinaven e Lucratis. O estilo final, que vale para as próximas habilidades, está em `docs/guia_estilo_efeitos.md`. Este arquivo fica como referência dos tempos de cada animação.

Lista do que a engine (Godot) precisa programar por cima dos sprites. Os frames de gatilho estão no `.tres` de cada herói (`metadata/impacto_<anim>` e `metadata/reacao_<anim>`).

## Gerais (todas as batalhas)
- Inimigo atingido: flash branco curto + recuo de alguns pixels (já usado nas prévias).
- Números de dano, tremor de tela leve no impacto e forte nas ultimates.
- Inimigos atacam só avançando um pouco; o efeito 3D de golpe aparece apenas no herói.
- Reação no frame de `reacao_*`: se o alvo morrer → `derrota`/`caido`; se quebrar (break) → animação de quebra (ainda a gerar para os inimigos).

## Caesar
- Ataque básico: rastro de velocidade branco no teleporte (dash_saida → dash_chegada) + corte 3D no impacto (os rastros brancos do sprite ficam).
- QTE aparar: faíscas no frame de impacto do `aparar`; contra-ataque com virote da besta de pulso.
- Hab. 1 (besta): virote 3D saindo no impacto.
- Hab. 2 (furacão): giro em área, cortes 3D no centro do grupo de inimigos a cada volta.
- Ultimate v2 (receita em `herois/caesar/batalha/ultimate_v2_receita.json`):
  - 40 passagens com rastro **verde veneno** atravessando o alvo, alternando os lados e acelerando;
  - corte 3D verde em cada passagem, com flash e recuo do alvo;
  - câmera girando em volta da cena;
  - corte em X final com tremor forte; reação (morte ou quebra) no frame 17 de `ult_x`.
- Item: brilho de cura ao terminar de beber.

## Guinaven
- **Todos os ataques são à distância:** ele nunca sai da posição (sem teleporte nem avanço). Todo dano chega ao inimigo por um projétil ou efeito 3D da engine, que sai da mão ou do cajado no frame de `impacto_*`.
- Ataque básico (Chama das Trevas): projétil de chama roxa saindo da palma no frame 11 de `ataque` e voando até o alvo; pequena explosão roxa no acerto (QTE quando atinge).
- Hab. 1 (Chamas de Laucaris):
  - `hab1_carga`: esfera de fogo 3D crescendo sobre a mão enquanto o jogador segura o botão (QTE de carga), com faíscas e brasas;
  - `hab1_lancar`: **bola de fogo 3D** (laranja e vermelha, do tamanho que a carga atingiu) sai da mão no frame 4, voa até o inimigo e **atinge o alvo** com explosão grande + explosão pequena nos inimigos ao lado; status Queimadura. O fogo desenhado no sprite some logo depois do arremesso, então a bola 3D é quem leva o golpe até o alvo.
- Hab. 2 (Tempestade Impetuosa): fluxo `hab2_inicio` → `hab2_raio` (loop, ele segura o raio apontado) até o raio 3D terminar todos os saltos → `hab2_fim`. Detalhe: estrela de energia no cristal (frame 11 do sprite); no último frame de `hab2_inicio` (`impacto_hab2_inicio` = 14) sai o **raio 3D roxo-elétrico** do cajado, atinge o primeiro alvo e **salta para até 3 inimigos** (QTE a cada salto), com faíscas e Paralisia. Enquanto o raio estiver ligado a um inimigo (durante todo o `hab2_raio`), ele fica **piscando dano**: flash roxo, tremidinha e faíscas a cada ~5 frames (ticks de dano), não só no primeiro contato. O sprite já desenha um raio curto e um relâmpago perto dele: o raio 3D continua dali até os alvos.
- Ultimate (Sussurro do Vazio): fluxo `ult_inicio` (impacto no último frame: abre o buraco negro) → `ult_pulso` × 2 com `ult_vazio` × 1 entre eles (impacto no frame 21 de cada pulso: explosão, QTE do anel e dano do pulso; `ult_vazio` segura a pose se precisar esperar) → `ult_final` (3º pulso, mais forte: ele crava o cajado no chão, impacto no frame 15 com explosão gigante e tremor forte; reação de morte/quebra no frame 22; termina na guarda). `ult_fim` fica como alternativa. Efeito: **buraco negro 3D aparece sobre os inimigos** no impacto de `ult_inicio` e acompanha os 3 pulsos (cada `impacto_ult_pulso` e o `impacto_ult_final` fazem o buraco negro pulsar com força, o 3º com a explosão maior e o colapso final); buraco negro de Nihil no centro do campo inimigo, puxando os inimigos, 3 pulsos com anel de QTE; cenário perde a cor (cinza e roxo), som abafa, silhueta dele sorrindo bem apagada ao fundo.
- Defesa (QTE de Barreira Arcana): `barreira` (escudo surge no frame 6 = `impacto_barreira`) → `barreira_segura` (loop enquanto o golpe inimigo bate) → `barreira_fim`. Efeito: faíscas/ondulação roxa no escudo no instante do bloqueio; QTE perfeito = som de cristal + texto "+10 PA". Se falhar, toca `dano`.

## Referência para a engine: prévias simuladas
Os vídeos de prévia já simulam os efeitos com os tempos certos e servem de base para programar no Godot:
- `video_todos_guinaven.py` → `Guinaven_Batalha_Todas.mp4`: projétil roxo (básico), esfera de fogo crescendo + bola de fogo + explosão com respingo (hab. 1), raio em cadeia com ticks de dano (hab. 2), faísca da barreira, partículas de cura, buraco negro com 3 pulsos e cenário cinza/roxo (ultimate), flash/recuo/tremor nos inimigos.
- `video_ult_teste.py` → `Caesar_Ult_Teste_alterna.mp4`: passagens com rastro verde, corte em X sobre o inimigo, morte no frame de reação.
- `video_todos.py` → `Caesar_Batalha_Todas.mp4`: fluxo completo do Caesar com dano e morte dos inimigos.
- Pontos de origem medidos nos sprites do Guinaven (posição do herói = centro da célula, pés na base): palma da chama ≈ (-28, -48); fogo sobre a mão na carga ≈ (+13, -77); ponta do cajado no raio ≈ (-58, -28), em pixels do jogo.
- Escala do jogo: o tremor de tela usa 3 px nos golpes normais e 6 px no golpe final das ultimates; o flash de dano dura 4 quadros (30 fps) e o recuo 14 quadros.

## Lucratis
- Ataque básico (Machadada): `salto` (no ar nos frames 6–19 = engine desloca até o alvo; impacto no frame 20 = machado crava no inimigo) → `salto_volta` (no ar nos frames 3–19, volta de costas para a posição). Posição de chegada: centro do inimigo + 70 px (escala do jogo) para a lâmina cair no centro do alvo. Efeito: impacto 3D no chão com estilhaços, tremor 3 px.
- `corrida_inicio` → `corrida` (loop) guardadas para a Hab. 2 (investida).
- Hab. 1 (Provocar), anim `hab1` (machado na mão): batidas no peito que aceleram de lento a rápido, no impacto (frame 33, grito com as runas acesas e cristais de gelo) → onda de choque azul-gelo saindo do peito + ícone de provocação sobre os inimigos + aura de Proteção nele; as runas azuis do sprite piscam durante o grito.
- Defesa (Bloqueio de Ferro): `bloqueio` (impacto 4 = QTE) → `bloqueio_segura` (loop) → `contra_ataque` (impacto 4, golpe leve; rastro branco do sprite fica) no perfeito; `bloqueio_fim` se só bloquear; `dano` se falhar. Efeito: faísca de metal no cabo no instante do bloqueio.
- Hab. 2 (Retaliação do Inverno): `corrida_inicio` → `corrida` (loop a 15 fps, ~1,2 s até o alvo) → `hab2_erguer` (impacto 6 = 1º tempo do QTE, machado congela no topo) → `hab2_golpe` (impacto 3 = 2º tempo do QTE, machado no chão com espinhos de gelo; termina na guarda) → `salto_volta`. Efeito: névoa e cristais de gelo no machado ao erguer; no impacto, explosão de espinhos de gelo 3D no alvo + chance de Congelamento (bloco de gelo no inimigo), tremor 4 px. O sprite já traz rastro e coroa de gelo.
- Ultimate (Avalanche da Fortaleza, ~13 s): `ult_inicio` → `ult_carga` ×2 (aura de gelo) → `ult_salto` (salta até a frente do grupo inimigo) → `ult_queda` (desce; medidor do QTE no começo dela; impacto 13 = machado crava, lago de gelo) → `ult_grito_inicio` → `ult_cravado` ×4 (grito contínuo com os espinhos de gelo pulsando) → `ult_grito_fim` → `ult_fim` (ele se levanta e arranca o machado sobre o gelo; reação de morte/quebra no frame 8, quando o gelo se desfaz; termina na guarda) → `ult_volta` (pulinho cômico de volta, virando de costas; no ar nos frames 0–6, engine leva até a posição). `ult_ar` fica disponível se o medidor precisar de mais tempo no ar. A cada ciclo dos loops, espinhos 3D sobem sob os inimigos e eles piscam/tomam dano. Efeitos: chão congela em ondas, brasão da Fortaleza em gelo no impacto, tremor 6 px, Proteção nos aliados. Camadas: enquanto ele está na frente do grupo (do impacto até o `ult_volta`), o sprite do Lucratis usa `no_depth_test` (o chão não corta o lago em linha reta) e a ordem de desenho segue a distância da câmera; os espinhos dos inimigos que ficam atrás dele na tela vão para trás dele (`render_priority` menor).
