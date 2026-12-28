# Fallenia: guia de estilo dos efeitos de batalha

Estilo aprovado em 27/12/2026, depois dos kits completos de Caesar, Guinaven e Lucratis. Toda habilidade nova segue esta receita. Toda mudança nos efeitos atualiza este guia no mesmo commit (regra do projeto, no `LEIAME.md`: qualquer mudança atualiza a documentação junto). O código fica em `scripts/efeitos_batalha.gd` (efeitos) e `scripts/animador_batalha.gd` (momentos de cada animação). Os efeitos 3D ficam em `vfx/fallenia/*.vfx.json`.

## A receita: pixel art + 3D

| Camada | Onde entra | Regra |
|---|---|---|
| Pixel art | O que sai do corpo do herói: projétil, chama, gelo, lascas, poeira | Mesmo tamanho de pixel, mesma paleta e mesma grade do sprite; anima em degraus (12 fps). Tem que parecer que saiu do personagem. |
| 3D | O impacto: luz, faíscas, estrela, anel de choque, distorção, espinhos | Efeitos maneki (`vfx/fallenia`), recoloridos na cor do herói. |
| Peso | Todo golpe que importa | Hit-stop (tela trava), tremor, clarão, tranco de câmera e o alvo empurrado para trás e voltando. |

- Se o sprite já tem um efeito desenhado que atrapalha, ele é apagado do sprite (ex.: chama do ataque da Guinaven, raio segurado na Hab. 2). Se o efeito do sprite é bom, ele fica e o código só acrescenta o peso (ex.: Retaliação e ultimate do Lucratis).
- Partículas em pixel art são gotas (`_tex_gota`), nunca quadradinhos.
- Uma habilidade por vez; cada uma é testada no jogo antes de seguir.

## Cor de cada herói

| Herói | Cor | Escuro | Claro | Usado em |
|---|---|---|---|---|
| Caesar | verde veneno | #0b2410 | #dcffc8 | veneno, cortes, quadro de impacto |
| Guinaven | roxo do Vazio | #14061f | #f2d4ff | fogo negro, raio, barreira, Vazio |
| Lucratis | azul-gelo | #08182a | #e2f6ff | gelo (#2ec3dc, #3be2f8, #bff4ff), aço (#707883, #9da8b0) |

## Quadro de impacto

- Tela escura com raios claros por 1 a 2 quadros, depois 1 quadro invertido. A técnica é a do Disparo da Mini-Besta e do aparar do Caesar: o efeito 3D completo (linhas se fechando antes do golpe, estrela de luz, quadro, anel de choque, distorção, faíscas).
- Entra no golpe principal de cada habilidade e no bloqueio perfeito. Nunca no ataque básico. Um só por golpe (o contra-ataque do Lucratis não tem, porque o bloqueio já teve).
- Arquivos: `quadro_impacto_caesar`, `quadro_impacto_guinaven`, `quadro_impacto_lucratis` (cópias do `impacto_virote` na paleta de cada um). Chamada: `_quadro_impacto("<heroi>", posicao)`.
- O hit-stop espera o quadro aparecer de verdade na tela antes de congelar (`_hit_stop_quando_quadro`), e o quadro some junto com o fim do congelamento. Até ele aparecer, o jogo anda no máximo ~0,035 s por quadro. Isso garante o quadro em PC lento (5 fps).

## Ultimates: modo cutscene

1. HUD fora e faixas de cinema (`_hud_foco(true)`); volta no fim.
2. A cor da cena muda para o tema do herói (verde, cinza e roxo, azul-gelo).
3. Câmera fechada no herói na carga e aberta no ataque, sem exagero no zoom.
4. Um momento de pausa com o close nos olhos do herói e a frase dele, no golpe mais forte.
5. Final com estouro grande: linhas radiais, clarão, tremor forte e hit-stop.

| Herói | Ultimate | Frase | Momento do close |
|---|---|---|---|
| Caesar | Ruptura Venenosa | — Já corre no seu sangue. | antes do X final |
| Guinaven | Sussurro do Vazio | — O nada também escuta. | no fim, com os olhos roxos |
| Lucratis | Avalanche da Fortaleza | — A montanha não recua. | último golpe, antes dos casulos estourarem |

## O que cada kit tem

### Caesar
- Ataque básico: corte verde e veneno no alvo.
- Disparo da Mini-Besta: impacto do virote com quadro de impacto.
- Furacão de Cortes Tóxicos: giros em área; quadro de impacto no último giro.
- Ruptura Venenosa: passagens com rastro verde formando uma teia, pausa com close, X final que estoura a tela.
- Defesa (aparar): faíscas douradas com quadro de impacto.

### Guinaven
- Ataque básico: chama negra em pixel art com explosão roxa.
- Chamas de Laucaris: bola de fogo em pixel art do tamanho da chama do sprite, saindo da mão; explosão com quadro de impacto.
- Tempestade Impetuosa: raio 3D que sai do cajado, passa por trás do Caesar e salta entre os alvos; quadro de impacto no fim.
- Barreira Arcana: escudo com onda e estilhaços; quadro de impacto no bloqueio.
- Sussurro do Vazio: buraco negro 3D com 3 pulsos, silhueta do Nihil surgindo da escuridão (só o sorriso nítido), silêncio, close com os olhos roxos.

### Lucratis
- Machadada (básico): poeira e lascas em pixel art, impacto 3D no chão, sem quadro de impacto.
- Provocar: 8 batidas no peito que aceleram; grito com anéis de gelo, quadro de impacto, linhas radiais, inimigos empurrados e o ícone de provocação sobre eles.
- Retaliação do Inverno: carga com câmera fechada, tela escura, cristais sugados para o machado; golpe com estouro de gelo, quadro de impacto e alvo jogado para trás.
- Avalanche da Fortaleza: borda de gelo quebrado (3D, animada) que cresce durante a ultimate; queda com riscos de velocidade; avalanche de neve rolando até o último inimigo; espinhos sob cada inimigo; casulos de cristal; close com a frase; casulos e borda estilhaçam em muitas lascas; escudo de gelo nos heróis (Proteção).
- Bloqueio de Ferro: faíscas de aço e gelo com quadro de impacto, escudo de gelo no machado, ele arrasta para trás; contra-ataque manda uma onda de gelo pelo chão até o inimigo.

## Ataques dos inimigos

- Mesma receita: o que sai do inimigo é pixel art na paleta dele; o impacto no herói é 3D; peso com hit-stop curto, tremor e o herói empurrado para trás. **Ataque de inimigo não tem quadro de impacto.**
- Testados um por vez na cena `cenas/batalha/TesteInimigos.tscn`. Primeiro todos os inimigos comuns; os chefes (Rei Tritão, Tritão Capitão, Chefe dos Bandidos, Matriarca Cristalina) ficam para depois.
- No quadro de impacto do ataque, o animador emite o momento `<NomeDoNo>:ataque` (ex.: `TritaoEscaramucador:ataque`) com o sprite do inimigo, o herói e a posição dele. Cada inimigo tem sua função em `efeitos_batalha.gd`.
- Tritões são de Água (manual de combate): paleta `_paleta_agua`, esguicho em pixel art `_esguicho_agua` (arcos de líquido que se quebram em gotas, feito do zero), impacto 3D `agua_impacto` (gotas pesadas, névoa, luz fria) e `agua_respingo_chao` (jato e gotinhas aos pés).
- Sem efeitos circulares no chão nos ataques de inimigo (anéis e ondas foram tirados a pedido).
- Captura de prints: congelar com `Engine.time_scale = 0`, não com `get_tree().paused` (os timers continuam no pause e apagam os efeitos antes do print).
- Projéteis mágicos: pixel art por dentro e uma casca 3D por fora (`_casca_agua`, shader `SH_BOLHA_AGUA`: transparente, borda com fresnel, reflexos, refração e balanço). Aprovado na Maga, na lança do Escaramuçador e nos anéis da Cantora. Não combinou com a onda no chão da Sentinela (cúpulas testadas e tiradas).

| Inimigo | Classe / elemento | Ataque | Situação |
|---|---|---|---|
| Tritão Escaramuçador | Ladino / Água | A estocada da lança dispara uma lança de água: jato em pixel art na ponta, dentro de uma casca 3D de água fina e comprida (a mesma da esfera da Maga). No impacto: a casca estoura, esguicho de arcos de água em pixel art que se quebram em gotas, gotas pesadas e névoa 3D, jato e gotinhas aos pés, herói escorrendo água e empurrado | feito |
| Sentinela de Coral | Guerreiro / Água | A maça de coral bate no chão e manda uma faixa de água correndo reto até o herói, com esguichos em pixel art brotando em sequência e lascas de coral rosa; no herói, impacto de água mais pesado com coral estilhaçando, sem congelar a tela | feito |
| Maga das Profundezas | Mago / Água | Mistura pixel art + 3D: a esfera de água em pixel art sai da mão dentro de uma casca 3D de água (transparente, borda brilhante, reflexos, refração, balançando como gelatina) e voa em arco com rastro de bolhas; no herói a casca estoura, esguicho de água, bolhas subindo e impacto de água | feito |
| Cantora das Marés | Bardo / Água | O canto na concha vira 3 anéis 3D de água (mesma casca transparente da esfera da Maga) viajando até o herói, soltando gotas e bolhas em pixel art, com notas musicais em pixel art flutuando junto; no herói, bolhas, esguicho leve e impacto de água fraco, sem congelar | feito |
| Bruxo Abissal | Bruxo / Água | O contorno branco do espírito foi apagado do sprite (quadros 10 a 12). No lugar, um espírito em pixel art feito do zero, na paleta da chama da mão dele (contorno quase preto, cinza-chumbo, miolo cinza-lilás, olhos cor de osso), voa ondulando até o herói com rastro de névoa; no herói, selo de maldição em pixel art piscando e névoa 3D escura (`abissal_impacto`), sem anel no chão | feito |
| Gigante das Marés | Berserker / Água | Estouro de água na ponta do tridente; onda de maré em 3D feita do zero (malha com silhueta cheia e crista enrolando, shader `SH_ONDA_AGUA`: claro na superfície, azul-escuro por dentro, correntes em pixel a 12 fps, espuma em blocos de pixel só na crista) com borrifo de espuma em pixel art; corre crescendo pelo chão, bate no herói e se desfaz em blocos de pixel (`desfaz`) com respingos da crista para a cauda. Sem esfera de água no impacto | feito |

## Cuidados técnicos

- Camadas de tela (CanvasLayer): borda de gelo 6, faixas de cinema 6, efeitos de tela 7, HUD 10, silêncio do Vazio 11, close 20, clarão 25, contraluz do Nihil 26.
- Na ultimate do Lucratis ele fica afundado no lago; o sprite usa `no_depth_test` para o chão não cortar o lago em linha reta. Os espinhos dos inimigos que ficam atrás dele na tela recebem `render_priority` menor (`_prioridade`).
- Efeitos que dependem do tempo de jogo ficam lentos durante o hit-stop; o que precisa correr em tempo real usa timers com `ignore_time_scale`.
- Teste com o jogo travado em 5 a 6 fps (`Engine.max_fps`) antes de aprovar: é o desempenho do PC sem placa de vídeo.

- Onda/volume de água em 3D: a câmera olha de frente, então a forma tem que estar na face voltada para ela (silhueta cheia), não numa lâmina fina, que de frente vira uma fita. A tentativa em pixel art puro e a lâmina com o shader da esfera foram recusadas.
