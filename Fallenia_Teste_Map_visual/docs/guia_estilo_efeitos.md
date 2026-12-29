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
- Furacão de Cortes Tóxicos: giros em área; o tornado verde e a nuvem nascem no quadro 6 (quando ele começa a girar) e ficam centralizados no Caesar, assim como os anéis de corte de cada volta; quadro de impacto no último giro.
- Ruptura Venenosa: passagens com rastro verde formando uma teia, pausa com close, X final que estoura a tela.
- Defesa (aparar): faíscas douradas com quadro de impacto.

### Guinaven
- Ataque básico: chama negra em pixel art com explosão roxa.
- Chamas de Laucaris: bola de fogo em pixel art do tamanho da chama do sprite, saindo da mão; explosão com quadro de impacto.
- Tempestade Impetuosa: raio 3D que sai do cajado, passa por trás do Caesar e salta entre os alvos; quadro de impacto no fim.
- Barreira Arcana: escudo com onda e estilhaços; quadro de impacto no bloqueio.
- Sussurro do Vazio: buraco negro 3D grande no estilo Gargantua (`SH_BURACO`, quad 11,4 x 6, sombra com ~0,8 de raio): sombra preta, anel de fóton fino, disco refratado abraçando a sombra por cima (largo) e por baixo (fino), disco de acreção achatado cortando a frente, estrias finas girando e um halo enorme de poeira escura em espiral; paleta roxa do Vazio com miolo quase branco. 3 pulsos, silhueta do Nihil surgindo da escuridão (só o sorriso nítido), silêncio, close com os olhos roxos.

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
| Bandido Lâmina | Ladino / sem elemento | Do fim do arco branco do sprite (quadro 4) sai uma meia-lua de aço em pixel art feita do zero (`SH_MEIALUA`: contorno escuro, aço escuro e claro, fio quase branco com brilho correndo) que voa até o herói deixando lascas de metal; no herói, X de dois cortes em pixel art (`SH_CORTE_X`, um depois do outro) no peito, lascas de aço e faíscas 3D. Sem anel de faísca e sem corte 3D grande (subia por cima do HUD) | feito |
| Bandido Arqueiro | Ladino / sem elemento | A flecha de 1 px do sprite (quadro 6) foi apagada; no lugar, flecha em pixel art feita do zero (`_tex_flecha`, 34x5: penas da cor da capa, haste de madeira, ponta de aço) voando reta e rápida com rastro de vento em pixel; no herói crava no peito, treme presa nele (acompanha o recuo) e some, com lascas de madeira, poeira e faíscas | feito |
| Bandido Brutamontes | Guerreiro / sem elemento | Versão simples (o terremoto com placas 3D ficou "nível de miniboss" e foi reduzido): rachaduras pequenas no chão (`rachadura_chao`, só a camada de rachaduras da machadada) onde o porrete bate e aos pés do herói, poeira e poucas pedras 3D, fenda em pixel art (`SH_FENDA`) até o herói com lufadas de poeira, e no herói estouro de terra pequeno (`_explosao_terra`), pedras, hit-stop curto e empurrão. O `_terremoto` com placas fica guardado para chefes | feito |
| Encrenqueiro Barbudo | Guerreiro / sem elemento | Briga de bar, tom cômico. Só em cima do herói, no quadro do golpe (7), sem nada saindo para a frente: estrela de "POW" em pixel art sem texto (`SH_POW`), lascas de madeira 3D (`_madeira_3d`), poeira e estrelinhas em pixel girando na cabeça (`_tonto`, presas ao herói) | feito |
| Encrenqueiro Gordo | Guerreiro / sem elemento | Só em cima do herói, no quadro da frigideira (5): estrela de "TÓIM" de metal (`_estrela_pow` com 6 pontas finas, prata e branco), faíscas 3D, respingo de cerveja em pixel art, herói amassa e volta (`_amassar`) e tonto (`_tonto`) | feito |
| Encrenqueiro Magro | Guerreiro / sem elemento | Só em cima do herói, no quadro da garrafada (8; ele não solta a garrafa): estrela de pancada verde e branca (`_estrela_pow`), cacos de vidro verde 3D transparentes (`_vidro_3d`) e em pixel art, respingo da bebida e tonto | feito |
| Lobo Cinza | Ladino / sem elemento | Simples, só em cima do herói e centralizado no corpo (`_centro_heroi`): três riscos de garra em pixel art (`SH_GARRA`, um depois do outro), tufos de pelo em pixel e um pouco de poeira. O arco da garrada já vem no sprite (quadro 5) | feito |
| Lobo Preto | Ladino / sem elemento | Simples, só em cima do herói e centralizado: mordida em pixel art (`SH_MORDIDA`, arcadas ∩ e ∪ com dentes intercalados) que aparece bem aberta, segura 0,1 s e fecha em 0,24 s (rápido demais não se vê fechar); ao fechar, pelo escuro, poeira, hit-stop e a boca chacoalha | feito |
| Aranha da Torre | Ladino / sem elemento | Simples, só em cima do herói e centralizado: teia em pixel art (`SH_TEIA`, 8 raios de comprimentos diferentes, fios poligonais) que se abre grudando, gotas de veneno verde em pixel e poeira. Nota: não redefinir `TAU` dentro de shader (já é constante do Godot) | feito |
| Aranha Cristalina | Guerreiro / Terra | A carapaça dispara (quadro 7) 5 estilhaços em pixel art (`_tex_estilhaco`, cores da carapaça) em leque, cada um num arco por cima (`_voo_estilhaco`, apontando para onde vai); no herói, cacos de cristal roxo 3D (`_vidro_3d` com cor) e brilhinhos em pixel; o último faz o hit-stop e o empurrão | feito |
| Escorpião da Torre | Ladino / Terra | Só em cima do herói, centralizado: o ferrão recortado da cauda do sprite (`assets/inimigos/escorpiao/escorpiao_ferrao.png`, quadro 10, só glândula e agulha) crava, treme e sai; choque em pixel art (`SH_CHOQUE`), faíscas amarelas 3D e o herói tremendo travado (`_tremer_no`, paralisia) | feito |
| Escorpião Cristalino | Guerreiro / Terra | Só em cima do herói, centralizado: ferrão de cristal recortado da cauda (`escorpiao_cristal_ferrao.png`, `_ferroada`), estrela de cristal roxa (`_estrela_pow`), cacos de cristal 3D e brilhinhos; pausa e tremor mais fortes | feito |

## Cuidados técnicos

- Camadas de tela (CanvasLayer): borda de gelo 6, faixas de cinema 6, efeitos de tela 7, HUD 10, silêncio do Vazio 11, close 20, clarão 25, contraluz do Nihil 26.
- Na ultimate do Lucratis ele fica afundado no lago; o sprite usa `no_depth_test` para o chão não cortar o lago em linha reta. Os espinhos dos inimigos que ficam atrás dele na tela recebem `render_priority` menor (`_prioridade`).
- Efeitos que dependem do tempo de jogo ficam lentos durante o hit-stop; o que precisa correr em tempo real usa timers com `ignore_time_scale`.
- Teste com o jogo travado em 5 a 6 fps (`Engine.max_fps`) antes de aprovar: é o desempenho do PC sem placa de vídeo.

- Onda/volume de água em 3D: a câmera olha de frente, então a forma tem que estar na face voltada para ela (silhueta cheia), não numa lâmina fina, que de frente vira uma fita. A tentativa em pixel art puro e a lâmina com o shader da esfera foram recusadas.

- Partículas de rastro presas a um projétil: ligar `emitting` com `set_deferred` depois de posicionar, senão a primeira leva sai no lugar errado.

- Golpe corpo a corpo de longe (o inimigo não chega no herói): quando o usuário pedir "só em cima do herói", não fazer nada viajando.

- Efeitos em cima do herói: centralizar no meio do corpo dele (`_centro_heroi`: pé + 0,95 m), não no ponto de alvo da animação, que fica mais alto.

- Quando o ataque precisa de uma parte do inimigo (ferrão, garra, arma), recortar do próprio sprite em vez de desenhar de novo: o usuário recusou o ferrão desenhado à mão.

- Todos os impactos de inimigos (inclusive os projéteis) ficam centralizados no meio do corpo do herói (`_centro_heroi`).
- Inimigo comum tem efeito simples; efeitos grandes (terremoto com placas, muitos estouros) ficam para chefes e minichefes.
- Turno do inimigo: os 3 cards dos heróis ficam recolhidos (sem menu de habilidades). O animador muda o painel para "inimigo" ao começar um ataque de inimigo, e a cena de teste dos inimigos mantém o painel assim.

### Miniboss e chefes
- Ordem: Chefe dos Bandidos, depois Tritão Capitão e Matriarca Cristalina (miniboss); Rei Tritão por último (chefe final).
- Têm quadro de impacto no golpe forte, na cor do chefe (`quadro_impacto_<chefe>.vfx.json`, feito a partir do do Caesar, sem os anéis).
- Ataque forte: a HUD e os cards somem durante o ataque para o foco ficar no golpe (`_foco_miniboss`, ligado pelo momento "<Nome>:inicio" que o animador emite no começo do ataque do inimigo) e voltam ~1 s depois do impacto.
- Chefe dos Bandidos (feito): super corte seco em meia-lua de aço 3D (mesmo shader e mesmo encaixe do Tritão Capitão, `SH_MEIALUA_AGUA` com `cor_dentro` de aço, sem vermelho). Nasce encaixado no arco do sprite do quadro 5 (borda de fora: (202,27), (234,63), (231,97); fino nas pontas, ~13 px no meio), acende de cima para baixo, cresce e gira a partir do começo do arco até a ponta cair no herói, e depois continua, atravessa o herói e sai pela borda da tela enquanto some. Recusados antes: o corte vermelho solto, a lâmina voando e o talho reto. Impacto aprovado: quadro de impacto vermelho, faíscas, lascas de aço, poeira, tremor forte, empurrão.
- Tritão Capitão: super corte de água em meia-lua 3D (`_malha_meialua` + `SH_MEIALUA_AGUA`, aditivo, sem teste de profundidade para não cortar no chão). Nasce encaixada no arco do sprite do quadro 5 (pontos do arco no sprite: (117,20), (238,34), (314,92); fina no começo, grossa perto da ponta e afiada na espada), acende de cima para baixo e depois cresce e gira a partir do começo do arco até a ponta cair no herói. A mira é o ponto do plano do capitão que aparece na tela sobre o herói (o herói está em outra profundidade). Depois do impacto o corte continua na direção do golpe, atravessa o herói e sai pela borda da tela enquanto some. Esguichos de água em pixel art pelo arco, quando ele já cresceu. No herói: quadro de impacto azul-escuro (`quadro_impacto_tritao_capitao`), `_impacto_agua` forte sem pausa própria, bolhas, tremor forte, empurrão. Feito.
- Matriarca Cristalina · Pinças (feito): meia-lua roxa de cristal 3D encaixada no arco do sprite do quadro 7 (borda de fora: (133,5), (296,120), (304,222); fina em cima, ~32 px perto da ponta e afiada), mesmo encaixe do Chefe dos Bandidos e do Capitão (`_meialua_encaixada`, genérico, reaproveitável nos próximos golpes): acende de cima para baixo, cresce até a ponta cair no herói e continua até sair da tela. No herói: quadro de impacto roxo (`quadro_impacto_matriarca_cristalina`), estilhaços de cristal 3D (duas levas), faíscas lilás, clarão, tremor forte, empurrão. HUD some no golpe. `_ponto_quadro` agora considera o `offset` do sprite (folhas de chefe com alturas diferentes).
- Matriarca Cristalina · Ferroada (feito): no quadro 10 o ferrão de cristal (recortado do sprite, `matriarca_ferrao.png`) dispara da ponta da cauda (pixel (298,112)) até o herói com um rastro roxo 3D (brilho + núcleo branco), crava, treme preso e some. No herói: quadro de impacto roxo, estrela de cristal em pixel art (6 pontas), estilhaços de cristal 3D, faíscas, tremor; paralisia: o herói fica travado tremendo, com faíscas lilás por ~0,9 s. HUD some no golpe.
- Matriarca Cristalina · Teia (feito): habilidade de atraso, sem efeito de impacto e sem esconder a HUD (a linha do tempo mostra o atraso). No quadro 10 a teia sai da ponta do leque (pixel (238,114)) no mesmo formato e com a mesma seda do sprite (`SH_REDE`): perto da boca é uma folha de fios retos na paleta do leque (#f0edf6, #dfd7e5, #c9c6d1, linhas de sombra #9e9ab2), com luz de cima, metade de baixo mais escura e borda de baixo escura, e um reflexo roxo correndo; longe da boca vira rede em losango. Ela se estica até o herói (mirando no ponto da tela sobre ele), com sombra macia no chão acompanhando. Ao atingir, vira um CASULO de seda (`SH_CASULO`: mesma paleta, fios em espiral enrolando de baixo para cima, luz em 3 degraus de cima/esquerda, base escura, contorno escuro na silhueta, sombra no chão, cabeça de fora, tremendo). O herói fica preso e lento (animação 0,25x, "LENTO", ~1,4 s) e o casulo racha em fiapos. As cores são pensadas em sRGB e convertidas para linear no shader (senão estouram em branco com o glow da cena).
- Matriarca Cristalina · Invocar filhotes (feito): só pode ser usado depois que os 2 cristais da arena foram destruídos; ela chama 2 aliados, cada um sorteado entre aranha, aranha de cristal, escorpião e escorpião de cristal, que ocupam os slots que eram dos cristais (como na luta normal, o de cristal vai para o slot de trás; os comuns (aranha, escorpião) usam a escala padrão sem ajuste; os de cristal são acertados pela tela: a proporção em relação ao Caesar fica igual à da cena de teste dos inimigos, em qualquer slot, mas o ajuste só encolhe (no fundo eles já ficam menores pela distância) (a câmera da arena do chefe é outra e o slot da frente fica perto dela)). Sem dano e sem esconder a HUD. O bulbo de cristal na ponta da cauda é o ovo: acende e pulsa como um coração, cada vez mais rápido até o quadro 13, puxando faíscas lilás (posição do bulbo seguida quadro a quadro). No quadro 13 estoura: clarão lilás, feixe de luz subindo ao teto (o chamado), anel de luz no ar, faíscas e tremor leve. ARANHAS: caem do alto (de fora da tela) penduradas num fio de teia visível (linha de seda #f0edf6 com brilho lilás), com faíscas caindo pelo fio; ao pousar estalam cacos de cristal, faíscas, poeira, lampejo lilás, e a aranha se achata e volta. ESCORPIÕES: saem do chão com a animação emergir própria (escalada para o corpo casar com o idle), com terra, pedras e cacos de cristal voando, luz lilás saindo do chão e tremor; ao terminar, poeira e lampejo.
- Matriarca Cristalina · Luta com 6 alvos (posições definidas em 29/12): A = Matriarca (metade cristalina, o sprite, atrás à esquerda), B = Metade Orgânica (`SlotOrganica`, um alvo próprio no mesmo corpo: mesmo retrato, sem ficha própria na linha do tempo), C e D = os 2 cristais da arena (60% do tamanho, um de cada lado dela: C atrás à direita em (-4.9,-6.9), D na frente à esquerda em (-6.2,1.5)), E e F = as 2 crias (`Cria1` atrás em (-2.4,-3.0), `Cria2` na frente em (-3.4,1.8); a de cristal vai para trás). Slot vazio fica sem barra e sem ficha até a cria chegar; a HUD tem `ativar_inimigo(slot, ativo, sprite, nome)` para alvos que entram e saem da luta, e a barra nunca sai da tela. INVOCAR na fase 1: chama as 2 crias e os cristais quebrados RENASCEM (energia em rastros lilás do peito dela até o toco, o cristal cresce do chão de uma vez com estalo, cacos, faíscas e luz, e a barra volta). Na fase 2 só chama as crias. CRISTAL QUEBRADO (pelos heróis ou pela fúria): explode em cacos 3D, fica o toco quebrado, a luz apaga e a barra sai. FÚRIA sem cristal de pé: no fim do grito ela chama as crias (animação de invocar). Teste: [Q] quebra os cristais. HUD ESPECIAL DA MATRIARCA: pequena (60%), no topo, embaixo da linha do tempo e centralizada com o sprite dela (sem sair da tela), uma moldura pintada a pincel como a linha do tempo (bloco escuro com sombra roxa deslocada) e o nome MATRIARCA CRISTALINA, com as duas barras lado a lado: A Metade Cristalina (vida roxa + tira dourada de Break) e B Metade Orgânica (vida cor de carne), divisor roxo no meio. As barras dela não ficam mais nos pés. Para derrotar a Matriarca, as duas metades têm que zerar (regra para o sistema de batalha).
- Matriarca Cristalina · Chuva de Cristais (feito) — a ULTIMATE dela, com cutscene no mesmo peso das ultimates dos heróis: golpe em área (todos os heróis), HUD some. CUTSCENE: faixas de cinema, cena escurecida e roxa (grade do Vazio), a câmera gira e aproxima até ela (rotação + fov, porque o tremor da batalha usa h/v_offset); no quadro 6 (pinças no alto) ela congela e um close do rosto dela pintado (mesmo estilo dos closes dos heróis; recortado da arte dela, `corte_matriarca.png`, fundo trocado por roxo escuro) atravessa a tela numa faixa roxa com a frase "— A Geoda não devolve o que engole." e um brilho de cristal varrendo; ~1,5 s depois corte seco: o close some, a câmera volta de uma vez ao plano aberto e ela desce as pinças. Carga: o chão treme cada vez mais, luz lilás pulsa sob os pés de cada herói e lasquinhas de cristal sobem. Quadro 10 (pinças no chão, pixel (250,240)): lampejo roxo, linhas radiais saindo das pinças, tranco de câmera, congelada, clarão, cacos e poeira; rachaduras lilás finas correm pelo chão até cada herói com espinhos de cristal pipocando no caminho; embaixo de cada herói explode um feixe de cristais 3D pontudos (prismas roxos translúcidos com brilho interno e contorno), quadro de impacto roxo, cacos, faíscas, luz e recuo. Os cristais tremem e estouram, e a CHUVA: cristais pontudos de verdade caem do alto (de fora da tela) em ondas sobre cada herói, ponta para baixo e com rastro de luz, cravam no chão e estilhaçam em cacos e faíscas. Tudo volta ~2,6 s depois do golpe. Sem efeito circular no chão.
- Matriarca Cristalina · Fase 2 / Fúria (em teste): abaixo de 50% de HP "a cristalização avança; ela quebra os cristais da arena". Cutscene: HUD some, faixas de cinema, grade roxa, a caverna treme cada vez mais e solta poeira e pedrinhas do teto, a câmera gira e aproxima até ela durante a transformação. Quadro 6 da fúria: as pinças cortam o ar (luz, tremor). Quadro 8, o GRITO (boca em (195,88)): corte seco ao plano aberto, lampejo roxo, linhas radiais da boca, anéis de grito saindo da boca, tranco e tremor longo, cristais caindo do teto e cravando no chão. Os 2 cristais da arena que ainda estiverem de pé tremem, piscam e explodem (cacos 3D, faíscas, poeira, luz, congelada curta; a barra deles some) e a energia de cada um voa em 12 rastros lilás em arco até o peito dela, que pisca acesa a cada um. No fim (quadro 15) ela fica FURIOSA: lascas lilás sobem da metade de cristal e os CRISTAIS DO CORPO BRILHAM E PULSAM (cópia do quadro atual por cima, aditiva, que só deixa passar os pixels de cristal roxo saturado; batimento de coração em dois toques + piscadas rápidas aleatórias, e uma luz lilás que pulsa junto). Some ao voltar para a fase 1 ou na derrota.

### Lutas de chefe: cenas de teste (Matriarca e Rei Tritão)
- `cenas/batalha/TesteChefeMatriarca.tscn` e `TesteChefeRei.tscn`: herdadas das arenas reais (`BatalhaGeodaMatriarca`, `BatalhaArenaReiTritao`), com `TestadorChefes` e `EfeitosBatalha`. Tab troca a luta, 0 recomeça, H troca o herói alvo (Caesar, Guinaven, Lucratis, Mikalel), 1 a 9 são as ações do chefe (lista no rodapé). Os heróis atacam pelo menu da HUD.
- Matriarca: 1 Pinças, 2 Ferroada, 3 Teia, 4 Invocar filhotes (as aranhas de reforço da arena descem do teto), 5 Chuva de Cristais, 6 Fase 2 (fúria), 7 Break, 8 Derrota, 9 Entrada.
- Rei Tritão: 1 Tridente, 2 Maremoto, 3 Regeneração, 4 Invocar tritões, 5 Fase 2 (fúria, da fase 1 para a 2), 6 Balada da Pérola (Mikalel), 7 Break, 8 Libertar (purificação, transformação e troca para `tritao_rei_sao`, confuso), 9 Entrada.
- Animador: `chefe_acao(k, acao, heroi)` toca a animação, emite "<Nome>:inicio" e "<Nome>:<acao>" no quadro de impacto (meta `impacto_<acao>` da folha) e aplica o dano (área: `chuva_cristais`, `maremoto`); `chefe_estado(k, estado)` faz fase2/fase1/break/derrota/libertar/entrada. Os pés ficam no chão em folhas de alturas diferentes pela meta `h_base` (altura do idle).
- Mikalel entra só para simular, com a sprite de exploração (`assets/herois/mikalel/batalha_teste/`: idle, balanço e balada tirando o alaúde das costas), sem card na HUD.
- Efeitos dos chefes: feitos um por vez, com aprovação de cada um, como nos inimigos comuns.

### Escala e estilo dos personagens
- A cena de comparação (TesteEscala) foi apagada depois da decisão (28/12).
- Resolução: fica a da arte atual (decidido em 28/12); arte em resolução maior foi descartada.
- **Decidido e aprovado (28/12): escala Final Fantasy e os posicionamentos abaixo. Aplicado em todas as cenas de batalha** por `scripts/escala_batalha.gd` (`EscalaBatalha.aplicar`, chamado pela HUD ao abrir a luta): heróis com pixel 0,0162 e animador com escala 0,648 (os efeitos dos heróis acompanham), inimigos pela tabela `ALTURA` (chefes 4,6 m; Capitão 3,4; Chefe dos Bandidos 3,0; fortes 2,75; comuns 1,6; lobos 1,2; aranha 1,1; escorpião 1,3; cristalinos 1,7–2,0), pés no chão, formações e no máximo 3 inimigos. Vale nas 6 arenas e nas cenas de teste (TesteEfeitos, TesteInimigos, TesteChefe*). Caverna, Estrada e Porão perderam o 4º slot de inimigo.
  - Heróis: pixel 0,0162 (~62 px/m). Formação: Lucratis (3, 0, 0,2), Caesar (4, 0, 3,4: mais perto da tela), Guinaven (6,8, 0, 0,4). Invocação logo atrás do portador (+0,15, 0, −1,8; Rei do Gelo −0,5 em x).
  - Luta de chefe (inimigos visíveis sem um cobrir o outro): chefe (−6, 0, −1,4), forte (−2,4, 0, −2,6), comum (0, 0, 1,0).
  - Luta normal (1 forte + 2 comuns, em diagonal do fundo para a frente): (−5,6, 0, −2,4), (−2,8, 0, −0,6), (−0,8, 0, 1,6).
  - **Toda batalha tem sempre 3 inimigos** (3 slots por arena; hoje Caverna, Estrada e Porão têm 4: passam a 3 quando a escala for aplicada).
- Invocações (jogo completo, fora da demo): cada herói tem a sua, logo atrás do portador (como as visões do FF): Caesar · Deusa Serpente (verde), Lucratis · Rei do Gelo (azul), Guinaven · Nihil (roxo). Arte reduzida para a mesma densidade de pixel dos heróis (corpo ~105 px, ~1,6x o herói) e com o mesmo pixel_size do herói dono; aparecem sólidas, como personagem (não aura). `assets/invocacoes/`, só idle;
- Hoje (28/12): heróis e inimigos comuns em 0,025 (40 px/m); Matriarca e Rei em 0,030 (33 px/m, menos nítidos); lobos em 0,016 (63 px/m, mais nítidos). Alturas: Caesar 1,63 m, Guinaven 1,55 m, Lucratis 2,33 m, tritões comuns 2,0 a 2,85 m, Capitão 3,73 m, Rei e Matriarca ~5,9 m. A decisão final de escala e estilo sai desta cena.

### Modo leve (todas as cenas)
- Autoload `ModoLeve` (`scripts/modo_leve.gd`): a tecla L liga e desliga em qualquer cena, fica salvo em `user://config.cfg` e vale também ao trocar de cena. Meia resolução no 3D, sem MSAA, e sem SSAO, SSIL, SDFGI, névoa volumétrica e reflexos de tela; ao desligar volta como a cena era. Aviso "MODO LEVE [L]" no canto da tela.
