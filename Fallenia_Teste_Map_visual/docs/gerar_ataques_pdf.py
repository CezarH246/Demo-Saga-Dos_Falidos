import re
from reportlab.lib.pagesizes import A4, landscape
from reportlab.platypus import (SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, Image, PageBreak, KeepTogether)
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib import colors
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from PIL import Image as PI
import os

pdfmetrics.registerFont(TTFont('DV', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
pdfmetrics.registerFont(TTFont('DVB', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'))
from reportlab.pdfbase.pdfmetrics import registerFontFamily
registerFontFamily('DV', normal='DV', bold='DVB', italic='DV', boldItalic='DVB')

ESCURO = colors.HexColor('#1d2233'); CINZA = colors.HexColor('#5b6275'); CLARO = colors.HexColor('#eef0f5')
VERDE = colors.HexColor('#2f9a1c'); ROXO = colors.HexColor('#8a24c3'); AZUL = colors.HexColor('#2ec3dc')
FEITO = colors.HexColor('#caecc8'); FAZER = colors.HexColor('#f9dca4'); DEPOIS = colors.HexColor('#e0e0e0')

s_tit = ParagraphStyle('t', fontName='DVB', fontSize=22, leading=27, textColor=ESCURO, spaceAfter=4)
s_sub = ParagraphStyle('s', fontName='DV', fontSize=10.5, leading=14, textColor=CINZA)
s_h1 = ParagraphStyle('h1', fontName='DVB', fontSize=16, leading=20, textColor=ESCURO, spaceBefore=4, spaceAfter=6)
s_h2 = ParagraphStyle('h2', fontName='DVB', fontSize=12.5, leading=16, textColor=ESCURO, spaceBefore=2, spaceAfter=3)
s_txt = ParagraphStyle('x', fontName='DV', fontSize=9.5, leading=13, textColor=colors.black)
s_cel = ParagraphStyle('c', fontName='DV', fontSize=8.5, leading=11, textColor=colors.black)
s_celb = ParagraphStyle('cb', parent=s_cel, fontName='DVB')
s_cab = ParagraphStyle('cab', parent=s_cel, fontName='DVB', textColor=colors.white)

LARG = landscape(A4)[0] - 24*mm
P = lambda t, s=s_cel: Paragraph(t, s)

def situ(t):
    cor = {'Feito': FEITO, 'Em teste': FEITO, 'A fazer': FAZER, 'Depois (chefe)': DEPOIS, 'Em andamento': FAZER}[t]
    return t, cor

def tabela(cab, linhas, larguras, cor_cab=ESCURO, col_situ=None):
    dados = [[P(c, s_cab) for c in cab]]
    estilos = [('BACKGROUND', (0,0), (-1,0), cor_cab), ('VALIGN', (0,0), (-1,-1), 'TOP'),
               ('GRID', (0,0), (-1,-1), 0.4, colors.HexColor('#c8ccd6')),
               ('LEFTPADDING', (0,0), (-1,-1), 4), ('RIGHTPADDING', (0,0), (-1,-1), 4),
               ('TOPPADDING', (0,0), (-1,-1), 3), ('BOTTOMPADDING', (0,0), (-1,-1), 3)]
    for i, l in enumerate(linhas, start=1):
        linha = []
        for j, c in enumerate(l):
            if col_situ is not None and j == col_situ:
                t, cor = situ(c)
                linha.append(P(t, s_celb)); estilos.append(('BACKGROUND', (j,i), (j,i), cor))
            else:
                linha.append(P(c, s_celb if j == 0 else s_cel))
        dados.append(linha)
        if i % 2 == 0:
            estilos.append(('BACKGROUND', (0,i), (col_situ-1 if col_situ else -1, i), CLARO))
    t = Table(dados, colWidths=[LARG*w for w in larguras], repeatRows=1)
    t.setStyle(TableStyle(estilos))
    return t

def img(caminho, largura_max, altura_max):
    w, h = PI.open(caminho).size
    r = min(largura_max / w, altura_max / h)
    return Image(caminho, width=w*r, height=h*r)

def rodape(c, doc):
    c.saveState(); c.setFont('DV', 8); c.setFillColor(CINZA)
    c.drawString(12*mm, 7*mm, 'Fallenia · Ataques e efeitos de batalha · heróis, inimigos e chefes')
    c.drawRightString(landscape(A4)[0]-12*mm, 7*mm, 'página %d' % doc.page)
    c.restoreState()

doc = SimpleDocTemplate('/mnt/user-data/outputs/fallenia/docs/ataques_e_efeitos.pdf', pagesize=landscape(A4),
    leftMargin=12*mm, rightMargin=12*mm, topMargin=11*mm, bottomMargin=13*mm,
    title='Fallenia: ataques e efeitos de batalha', author='Fallenia')
H = []
PR = '/mnt/user-data/outputs/prints/'
PI_ = '/tmp/pdfimg/'

# ---------------- capa / resumo
H.append(Paragraph('Fallenia: ataques e efeitos de batalha', s_tit))
H.append(Paragraph('Acompanhamento do kit de efeitos dos heróis e dos ataques dos inimigos e chefes. Situação em 28/12/2026. '
    'Classe, elemento e destaque de cada inimigo vêm do manual de combate; a receita dos efeitos, do guia <b>docs/guia_estilo_efeitos.md</b>.', s_sub))
H.append(Spacer(1, 8))
H.append(tabela(['Grupo', 'Total', 'Feito', 'A fazer', 'Onde testar'], [
    ['Heróis (Caesar, Guinaven, Lucratis)', '3 kits completos (15 ações)', '15', '0', 'cenas/batalha/TesteEfeitos.tscn'],
    ['Inimigos comuns', '18', '18 (todos)', '0', 'cenas/batalha/TesteInimigos.tscn (um por vez, Z/X)'],
    ['Chefes', '4', '2 (Chefe dos Bandidos, Tritão Capitão)', '2', 'TesteInimigos.tscn (miniboss) · TesteChefeMatriarca / TesteChefeRei (chefes)'],
], [0.25, 0.2, 0.17, 0.15, 0.23]))
H.append(Spacer(1, 6))
H.append(Paragraph('<b>Escala (28/12):</b> estilo Final Fantasy, aplicada em todas as batalhas por scripts/escala_batalha.gd. Heróis menores e mais nítidos (pixel 0,0162; efeitos dos heróis acompanham, escala 0,65); '
    'inimigos por altura: chefes 4,6 m, Capitão 3,4 m, Chefe dos Bandidos 3,0 m, fortes 2,75 m, comuns 1,6 m (herói ~1,05 m). Sempre 3 inimigos; luta de chefe e luta normal com formações sem sobreposição. '
    'Invocações (jogo completo) 1,6x o herói, atrás do portador.', s_sub))
H.append(Spacer(1, 10))
H.append(Paragraph('A receita (vale para heróis e inimigos)', s_h1))
H.append(tabela(['Camada', 'Onde entra', 'Regra'], [
    ['Pixel art', 'O que sai do corpo: projétil, chama, água, gelo, lascas, poeira', 'Mesmo tamanho de pixel e paleta do sprite; partículas em gota, nunca quadradas. Tem que parecer que saiu do personagem.'],
    ['3D', 'O impacto no alvo', 'Luz, faíscas, estrela, anel de choque (efeitos maneki em vfx/fallenia), na cor de quem ataca.'],
    ['Peso', 'Todo golpe que importa', 'Hit-stop, tremor, clarão e o alvo empurrado para trás e voltando.'],
    ['Quadro de impacto', 'Golpe principal das habilidades e bloqueio perfeito dos heróis', 'Nunca no ataque básico dos heróis. Ataque de inimigo comum não tem. Chefes: a decidir (sugestão: só nos golpes especiais, na cor do chefe).'],
    ['Ultimates', 'Heróis (e talvez os golpes finais dos chefes)', 'Modo cutscene: HUD fora, faixas de cinema, cor da cena no tema, close nos olhos com a frase no golpe mais forte.'],
], [0.12, 0.3, 0.58]))
H.append(PageBreak())

# ---------------- herois
H.append(Paragraph('1. Heróis: kits completos', s_h1))
herois = [
  ('Caesar', 'Ladino · verde veneno (#0b2410 / #dcffc8)', VERDE, [
    ['Ataque básico (Lâminas Gêmeas)', 'Corte verde e veneno no alvo', 'Não', 'Feito'],
    ['Disparo da Mini-Besta', 'Virote 3D; impacto com estrela e faíscas verdes', 'Sim', 'Feito'],
    ['Furacão de Cortes Tóxicos', 'Giros em área com cortes 3D no grupo; tornado nasce no início da rotação, centralizado no Caesar', 'Sim, no último giro', 'Feito'],
    ['Ruptura Venenosa (ult)', 'Passagens com rastro verde formando teia; pausa com close "— Já corre no seu sangue."; X final que estoura a tela', 'Cutscene', 'Feito'],
    ['Defesa (aparar)', 'Faíscas douradas no aparar', 'Sim', 'Feito'],
   ], ['besta_impacto.png', 'furacao_caesar.png', 'ult_caesar_cutscene.jpg']),
  ('Guinaven', 'Mago · roxo do Vazio (#14061f / #f2d4ff)', ROXO, [
    ['Ataque básico (Chama das Trevas)', 'Chama negra em pixel art; explosão roxa', 'Não', 'Feito'],
    ['Chamas de Laucaris', 'Bola de fogo em pixel art do tamanho da chama do sprite, saindo da mão; explosão', 'Sim', 'Feito'],
    ['Tempestade Impetuosa', 'Raio 3D do cajado, passa por trás do Caesar e salta entre alvos', 'Sim, no fim', 'Feito'],
    ['Sussurro do Vazio (ult)', 'Buraco negro 3D grande estilo Gargantua (sombra, anel de fóton, disco refratado e disco achatado, halo de poeira escura) com 3 pulsos; silhueta do Nihil (só o sorriso nítido); close com olhos roxos "— O nada também escuta."', 'Cutscene', 'Feito'],
    ['Defesa (Barreira Arcana)', 'Escudo com onda e estilhaços', 'Sim', 'Feito'],
   ], ['bola_fogo_voo.png', 'tempestade_raio.png', 'ult_guinaven.png']),
  ('Lucratis', 'Berserker · azul-gelo (#08182a / #e2f6ff)', AZUL, [
    ['Ataque básico (Machadada)', 'Poeira e lascas em pixel art; impacto 3D no chão', 'Não', 'Feito'],
    ['Provocar', '8 batidas no peito; grito com anéis de gelo, linhas radiais, inimigos empurrados e ícone de provocação', 'Sim', 'Feito'],
    ['Retaliação do Inverno', 'Cacos de cristal 3D sugados para o machado; estrela de cristais; no golpe o chão congela em células de gelo e uma coroa de cristais transparentes irrompe sob o alvo e estoura em cacos 3D', 'Sim', 'Feito'],
    ['Avalanche da Fortaleza (ult)', 'Borda de geada em vinheta (orgânica, fundo desfocado); carga com cacos de cristal sugados e chão congelando; impacto com coroa de cristais e cacos 3D; avalanche em linha de chão congelado e cristais; coroas de cristal sob cada inimigo; casulo de gelo transparente com o inimigo congelado dentro; close "— A montanha não recua."; o bloco vira cacos 3D que quicam e ficam no chão', 'Cutscene', 'Feito'],
    ['Defesa (Bloqueio de Ferro)', 'Faíscas de aço e gelo, escudo de gelo; contra-ataque com onda de gelo pelo chão', 'Sim, no bloqueio', 'Feito'],
   ], ['provocar.png', 'retaliacao_golpe.png', 'avalanche_cutscene.png']),
]
for nome, info, cor, linhas, fotos in herois:
    bloco = [Paragraph(nome + '  <font name="DV" size="10" color="#5b6275">' + info + '</font>', s_h2),
             tabela(['Ação', 'Efeito', 'Quadro de impacto', 'Situação'], linhas, [0.2, 0.56, 0.12, 0.12], cor_cab=cor, col_situ=3)]
    fl = [img(PR + f, LARG/3 - 6, 30*mm) for f in fotos if os.path.exists(PR + f)]
    if fl:
        bloco.append(Spacer(1, 4)); t = Table([fl], colWidths=[LARG/3]*len(fl)); t.setStyle(TableStyle([('ALIGN',(0,0),(-1,-1),'CENTER')])); bloco.append(t)
    H.append(KeepTogether(bloco)); H.append(Spacer(1, 8))
H.append(PageBreak())

# ---------------- inimigos comuns
H.append(Paragraph('2. Inimigos comuns: ataques', s_h1))
H.append(Paragraph('Um por vez na cena de teste. Ordem de trabalho = ordem desta lista. O quadro marcado em vermelho é o de impacto (onde o efeito dispara). '
    'Tritões são de Água: paleta de água e impacto 3D <b>agua_impacto</b>.', s_txt))
H.append(Spacer(1, 6))
inimigos = [
 ('tritao_escaramucador','Tritão Escaramuçador','Ladino','Água','Emboscada','Recua a lança e dá a estocada (quadro 4).',
  'A estocada dispara uma lança de água: jato em pixel art dentro de uma casca 3D de água fina e comprida. No impacto: a casca estoura, esguicho de arcos de água que se quebram em gotas, gotas pesadas e névoa 3D, herói escorrendo água e empurrado. Sem anéis no chão. Como a Chama das Trevas da Guinaven, mas em água.','Feito'),
 ('tritao_sentinela_coral','Sentinela de Coral','Guerreiro','Água','Protege aliados · tem Break','Ergue a maça de coral atrás do escudo e bate de cima para baixo (quadro 6).',
  'A pancada no chão manda uma faixa de água correndo reto até o herói, com esguichos em pixel art brotando em sequência e lascas de coral rosa; no herói, impacto de água mais pesado, coral estilhaçando, tremor maior. Lembra a Machadada e o contra-ataque do Lucratis. Sem congelar a tela.','Feito'),
 ('tritao_maga_profundezas','Maga das Profundezas','Mago','Água','Magia de Água','Junta uma esfera de água no cajado (quadros 5 a 8) e lança (quadro 9).',
  'Pixel art + 3D: a esfera de água em pixel art sai da mão dentro de uma casca 3D de água (transparente, reflexos, balança como gelatina) e voa em arco com rastro de bolhas; no herói a casca estoura com esguicho, bolhas subindo e impacto de água. Lembra a bola de fogo da Guinaven.','Feito'),
 ('tritao_cantora_mares','Cantora das Marés','Bardo','Água','Sustenta os tritões','Canta na concha e gira a cauda (quadro 10).',
  'Pixel art + 3D: 3 anéis 3D de água (casca transparente como a esfera da Maga) saem da concha até o herói soltando bolhas em pixel art, com notas musicais em pixel art flutuando; no herói, bolhas, esguicho leve e impacto fraco, sem congelar.','Feito'),
 ('tritao_bruxo_abissal','Bruxo Abissal','Bruxa','Água','Maldições','Carrega com o cajado de crânio e conjura uma forma espectral (quadros 10 a 12).',
  'Contorno branco do sprite apagado; no lugar, espírito em pixel art na cor da chama da mão dele (preto e cinza-chumbo) voando ondulando até o herói; no herói, selo de maldição em pixel art piscando e névoa 3D escura.','Feito'),
 ('tritao_gigante_mares','Gigante das Marés','Berserker','Água','Tridente pesado · fraco a todas as classes','Recua o tridente e estoca (quadro 7).',
  'Estocada estoura água na ponta do tridente e levanta uma onda de maré em 3D (corpo cheio de água, crista enrolando com espuma em pixel art) que cresce correndo pelo chão; bate no herói e se desfaz em blocos de pixel e respingos, da crista para a cauda. Hit-stop curto, tremor forte, herói empurrado.','Feito'),
 ('bandido_lamina','Bandido Lâmina','Ladino','Nenhum','Emboscada','Corte em arco (quadro 4); o sprite já desenha o arco branco.',
  'Do fim do arco do sprite sai uma meia-lua de aço em pixel art (feita do zero) que voa até o herói deixando lascas de metal; no herói, X de dois cortes em pixel art, lascas de aço e faíscas 3D. Hit-stop curto, tremor leve, herói empurrado.','Feito'),
 ('bandido_arqueiro','Bandido Arqueiro','Ladino','Nenhum','Ataca de longe','Puxa a corda e solta a flecha (quadro 6).',
  'Flecha do sprite (quadro 6) apagada; no lugar, flecha em pixel art feita do zero (penas da cor da capa, haste de madeira, ponta de aço) voando reta com rastro de vento em pixel; no herói ela crava no peito, treme presa nele e some, com lascas de madeira, poeira e faíscas. Hit-stop curto, tremor leve, herói empurrado.','Feito'),
 ('bandido_brutamontes','Bandido Brutamontes','Guerreiro','Nenhum','Escudo grande · tem Break','Ergue o porrete e bate (quadro 5).',
  'Versão simples (inimigo comum): o porrete bate no chão com rachaduras pequenas, poeira e poucas pedras 3D; uma fenda em pixel art corre até o herói com lufadas de poeira; no herói, rachaduras pequenas, estouro de terra pequeno, pedras, hit-stop curto e empurrão.','Feito'),
 ('encrenqueiro_barbudo','Encrenqueiro Barbudo','Guerreiro','Nenhum','Tutorial (briga de bar)','Avança e golpeia esticando o braço (quadro 7).',
  'Briga de bar, tom cômico, só em cima do herói (nada voando): estrela de "POW" em pixel art sem texto, lascas de madeira 3D, poeira e estrelinhas em pixel girando em volta da cabeça (tonto). Hit-stop curto, tremor leve.','Feito'),
 ('encrenqueiro_gordo','Encrenqueiro Gordo','Guerreiro','Nenhum','Tutorial (briga de bar)','Balança a frigideira (quadro 5).',
  'Só em cima do herói: estrela de "TÓIM" de metal em pixel art (prata e branco, pontas finas, sem texto), faíscas 3D, respingo de cerveja em pixel art, o herói amassa e volta (desenho animado) e estrelinhas de tonto na cabeça.','Feito'),
 ('encrenqueiro_magro','Encrenqueiro Magro','Guerreiro','Nenhum','Tutorial (briga de bar)','Golpeia com a garrafa verde (quadro 8).',
  'Só em cima do herói (ele não solta a garrafa): estrela de pancada em pixel art verde e branca, cacos de vidro verde 3D transparentes girando e cacos em pixel, respingo da bebida e estrelinhas de tonto.','Feito'),
 ('lobo_cinza','Lobo Cinza','Ladino','Nenhum','Ataca em bando','Salta e dá a garrada (quadro 5).',
  'Só em cima do herói, centralizado no corpo: três riscos de garra em pixel art (vermelho-escuro com centro claro) rasgando em diagonal um depois do outro, tufos de pelo em pixel art e um pouco de poeira. Hit-stop bem curto, tremor leve.','Feito'),
 ('lobo_preto','Lobo Preto','Ladino','Nenhum','Ataca em bando','Avança e morde (quadro 7).',
  'Só em cima do herói, centralizado: duas arcadas de dentes em pixel art (presas maiores no meio, dentes de baixo entre os de cima) aparecem bem abertas, seguram e fecham devagar; ao fechar, tufos de pelo escuro e poeira, a boca chacoalha. Hit-stop curto, tremor leve.','Feito'),
 ('aranha','Aranha da Torre','Ladino','Nenhum','Teia e Veneno','Avança e pica (quadro 5).',
  'Só em cima do herói, centralizado: teia em pixel art (8 raios, fios em volta, levemente torta) se abre grudando no herói, gotas verdes de veneno em pixel art e um pouco de poeira. Hit-stop bem curto, tremor leve.','Feito'),
 ('aranha_cristal','Aranha Cristalina','Guerreiro','Terra','Carapaça de cristal · tem Break','Os cristais da carapaça acendem e disparam (quadros 4 a 7).',
  'No quadro 7 a carapaça dispara 5 estilhaços de cristal em pixel art (cores da carapaça) em leque, cada um num arco; no herói cada um estoura em cacos de cristal roxo 3D transparentes e brilhinhos em pixel; o último traz luz roxa, hit-stop, tremor e empurrão.','Feito'),
 ('escorpiao','Escorpião da Torre','Ladino','Terra','Paralisia','Ferroada com faísca amarela (quadro 6).',
  'Só em cima do herói, centralizado: o ferrão recortado da cauda do sprite crava no peito, treme preso e sai; raios curtos de choque em pixel art piscando a 12 fps, faíscas amarelas 3D e o herói tremendo travado (paralisia), sem empurrão.','Feito'),
 ('escorpiao_cristal','Escorpião Cristalino','Guerreiro','Terra','Guarda a geoda · tem Break','A cauda brilha e ferroa com estrela roxa (quadro 7).',
  'Só em cima do herói, centralizado: o ferrão de cristal recortado da cauda do sprite crava no peito; estrela de cristal em pixel art roxa, cacos de cristal roxo 3D e brilhinhos; hit-stop e tremor mais fortes, herói empurrado.','Feito'),
]
def ficha(i, pasta, nome, classe, elem, dest, anim, efeito, s):
    t, cor = situ(s)
    cab = Table([[P('<b>%d. %s</b>' % (i, nome), ParagraphStyle('n', parent=s_cel, fontSize=11, leading=14)),
                  P('%s · %s · %s' % (classe, elem, dest)), P('<b>%s</b>' % t)]],
                colWidths=[LARG*0.3, LARG*0.55, LARG*0.15])
    cab.setStyle(TableStyle([('BACKGROUND',(0,0),(1,0),CLARO),('BACKGROUND',(2,0),(2,0),cor),('VALIGN',(0,0),(-1,-1),'MIDDLE'),
                             ('BOX',(0,0),(-1,-1),0.4,colors.HexColor('#c8ccd6'))]))
    longo = len(efeito) > 2500   # texto do chefe que nao cabe numa celula: vai embaixo, em paragrafos que quebram pagina
    corpo = Table([[img(PI_ + pasta + '.png', LARG*0.5, 30*mm),
                    [P('<b>Animação:</b> ' + anim)] + ([] if longo else [Spacer(1,3), P('<b>Efeito recomendado:</b> ' + efeito)])]],
                  colWidths=[LARG*0.52, LARG*0.48])
    corpo.setStyle(TableStyle([('VALIGN',(0,0),(-1,-1),'TOP'),('BOX',(0,0),(-1,-1),0.4,colors.HexColor('#c8ccd6'))]))
    if not longo:
        return KeepTogether([cab, corpo, Spacer(1, 6)])
    partes = [KeepTogether([cab, corpo]), Spacer(1, 3)]
    for k, trecho in enumerate(re.split(r'(?<=\.) (?=[A-ZÁÉÍÓÚÂÊÔÃÕ][^.]{0,60}\((?:feito|em andamento|ULTIMATE))', efeito)):
        partes.append(P(('<b>Efeito recomendado:</b> ' if k == 0 else '') + trecho))
        partes.append(Spacer(1, 2))
    partes.append(Spacer(1, 6))
    return partes
for i, e in enumerate(inimigos, 1):
    H.append(ficha(i, *e))
H.append(PageBreak())

# ---------------- chefes
H.append(Paragraph('Escala dos inimigos nas lutas de chefe', s_h1))
H.append(Paragraph('Escala dos inimigos nas lutas de chefe (invocados e reforços). A câmera de cada arena de chefe é outra e o lugar da frente fica perto dela, então o tamanho é acertado pela altura do corpo na tela, medida em Caesars (o Caesar é a medida; o Lucratis aparece com 1,07). Regra: tritão comum um pouco maior que o Lucratis; o forte atrás ~8% maior que o comum da frente e, na frente, como o escorpião cristalino; aranhas e escorpiões = valores aprovados na luta da Matriarca; os outros proporcionais à altura em metros da mesma família. O forte vai para o lugar de trás e o comum para a frente. Código: EscalaBatalha.ESCALA_TELA e EscalaBatalha.ps_na_tela(tipo, sprite, lugar, k) (k = 0 trás, 1 frente).', s_txt))
H.append(Spacer(1, 4))
_esc = Table([[P('<b>Inimigo</b>'), P('<b>Altura</b>'), P('<b>Trás</b>'), P('<b>Frente</b>')]] + [[P(a), P(b), P(c), P(d)] for a, b, c, d in [('Tritões comuns (Escaramuçador, Maga, Cantora, Bruxo)', '1,6 m', '1,12', '1,18'), ('Bandidos comuns (Lâmina, Arqueiro) e Encrenqueiros', '1,6 m', '1,12', '1,18'), ('Tritões fortes (Sentinela de Coral, Gigante das Marés)', '2,75 m', '1,27', '1,42'), ('Bandido Brutamontes', '2,75 m', '1,27', '1,42'), ('Lobos (cinza, preto)', '1,2 m', '0,84', '0,89'), ('Aranha', '1,1 m', '0,63', '0,89'), ('Aranha Cristalina', '1,7 m', '0,97', '1,09'), ('Escorpião', '1,3 m', '0,74', '1,06'), ('Escorpião Cristalino', '2,0 m', '1,14', '1,28'), ('Tritão Capitão (minichefe, referência)', '3,4 m', '1,57', '1,76'), ('Bandido Chefe (minichefe, referência)', '3,0 m', '1,39', '1,55')]],
             colWidths=[LARG*0.58, LARG*0.14, LARG*0.14, LARG*0.14])
_esc.setStyle(TableStyle([('BACKGROUND',(0,0),(-1,0),CLARO),('GRID',(0,0),(-1,-1),0.4,colors.HexColor('#c8ccd6')),('VALIGN',(0,0),(-1,-1),'MIDDLE')]))
H.append(_esc)
H.append(PageBreak())
H.append(Paragraph('3. Chefes: depois dos comuns', s_h1))
H.append(Paragraph('Chefes têm golpes mais longos e merecem tratamento de cena. Sugestão: o golpe forte de cada um ganha quadro de impacto na cor do chefe '
    'e, no Rei Tritão, um momento de cutscene como as ultimates dos heróis. A decidir quando chegarmos neles.', s_txt))
H.append(Spacer(1, 6))
chefes = [
 ('tritao_capitao','Tritão Capitão','Guerreiro','Água','Chefe · Break 200','Saca a espada e corta em arco com um rastro de água (quadro 5).',
  'Miniboss. A HUD some durante o ataque. Super corte de água em 3D em meia-lua, com a silhueta do arco do sprite e bem maior: nasce encaixada no arco do sprite, forma de cima para baixo e cresce até a ponta cair no herói, depois continua, atravessa o herói e sai pela borda da tela (fio branco por fora, água azul por dentro), com esguichos de água em pixel art pelo arco; no herói, quadro de impacto azul-escuro, impacto de água pesado, bolhas, tremor forte e empurrão.','Feito'),
 ('tritao_rei','Rei Tritão','Chefe final','Água (fraco a Vazio)','Regeneração · Break 400 · fases de purificação e transformação','Carrega energia dourada no tridente (quadros 5 a 7) e dispara um raio (quadro 9); ataque de 30 quadros.',
  'Tridente (feito): HUD some. Carga: as veias de ouro do sprite (pergaminho, veias, olhos, tridente) acendem em ondas a partir do peito; a água do chão sobe em esguichos e gotas que voam até o topo do tridente, onde cresce uma esfera de água com miolo dourado; cena escurece, câmera fecha, brilho em estrela no topo. Estocada (quadro 9): congelada, clarão, soco de zoom; a esfera estoura e três lanças de água com um fio dourado vão até o herói. Impacto: quadro de impacto dourado, marca do tridente (três riscos dourados), jorro atravessando o herói, a água chove de volta sobre ele, tremor forte. Ondas da arena centradas no Rei. Maremoto (feito, ULTIMATE): cutscene; a água da arena sobe, gotas voam até o tridente erguido, as veias de ouro pulsam; close pintado do Rei (arte de referência) com a frase "— O mar não perdoa."; o tridente crava (quadro 9): lampejo, linhas radiais, gêiser; uma maré 3D com a textura da bolha de água cobre a tela inteira e atravessa da esquerda para a direita, com crista de espuma, veios dourados e correnteza; cada herói é atingido quando a água chega e segue arrastado, levando 6 hits com o TOTAL no final; o Rei fica cravado com o tridente no chão, brilhando em dourado, até a maré baixar; ficam debaixo d\'água e a água escoa. Regeneração (feito): muitas partículas de ouro com rastro são absorvidas pelo peito (ele pisca a cada uma), a água do mar sobe para dentro dele, o anel dourado ganha faíscas e, no pico dele, ele absorve o poder do pergaminho e se cura: um campo de cura verde-água se abre aos pés dele (disco com dois anéis, cruzes "+" e estrelinhas subindo) (+HP verde, barra sobe); depois o pergaminho vazio reativa: o ouro volta a correr pelas veias escuras em batidas e o peito estoura com impacto forte (quadro de impacto dourado, linhas radiais, onda de choque, veias acendendo todas); no rugido as veias ficam acesas. O campo de cura fica ativo aos pés dele (com o ícone de regeneração na HUD) e cura 8% no começo de cada turno até a Balada da Pérola desfazê-lo; a Balada corta a cura por 2 turnos (3 com Encore), com ícone de cura bloqueada na HUD, e depois ele pode regenerar de novo. HUD especial do Rei (pintada): coroa, nome, emblema do pergaminho, barra de vida e o Break travado por correntes até a Balada; na fúria a moldura pulsa (vale também para a Matriarca). Invocar tritões (feito): ele ruge e aponta; as veias de ouro acendem e a luz junta na mão que aponta; na ordem (quadro 3) um pulso dourado sai da mão, faíscas e tremor curto, e o ouro corre da mão até os 2 lugares de invocação. Em cada lugar o chão borbulha com um anel dourado e sobe uma coluna de água em pixel art (pé largo, faixas e fio de espuma subindo, coroa de espuma, spray e brilhos de ouro) com a silhueta escura do tritão subindo dentro; a coluna desaba em fios e respingos e o tritão aparece molhado, clareia com um lampejo dourado e fica pingando; aí a barra dele entra na HUD. São 2 tritões, sorteados entre todos os comuns e fortes (menos o Capitão, que é minichefe); o forte fica no lugar de trás (Cria1), o comum na frente (Cria2), lugares novos na cena BatalhaArenaReiTritao. Renascer da espuma (feito): cada tritão invocado renasce uma única vez; na primeira queda o corpo caído afunda numa poça de espuma que borbulha, partículas de ouro correm do peito do Rei até a poça e ele volta subindo numa coluna de água (a mesma da invocação), com "Renasce!" e a barra voltando a 30%; na segunda queda ele se desfaz em água e a barra sai da HUD. Tamanho: segue a escala dos invocados da Matriarca, medida na tela em relação ao Caesar: os comuns ficam do tamanho do Lucratis na tela (1,07 o Caesar) ou um pouco maiores (1,12 atrás / 1,18 na frente) e os fortes (Sentinela, Gigante) mantêm a mesma diferença que a Matriarca mostra entre o escorpião/aranha normal e o cristalino: o forte atrás fica ~8% maior que o comum da frente (1,27) e, na frente, 1,42 (`_alvo_tritao` no testador). Teste: [K] derruba um tritão invocado. Fúria / fase 2 (feito): HUD some, cena escurece e a câmera fecha devagar; na transição as veias de ouro pulsam cada vez mais rápido, a água do chão treme em respingos e o ouro sobe em volta dele, e o chão começa a tremer. Rugido (quadro 9 da fúria): quadro de impacto dourado, clarão, linhas radiais da boca, soco de zoom, tranco, tremor forte e longo, 6 anéis de som (dourado e azul) saindo da boca e 3 ondas de choque correndo pela água do chão levantando respingos. Raios (quadros 11 a 15): faíscas e lampejos dourados estalando pelo corpo, veias todas acesas. Os quadros 16-17 da folha (círculo amarelo chapado) ficam cobertos por um clarão dourado. Na fase 2 fica uma aura dourada leve: contorno fino da silhueta (copia o quadro atual do sprite) com línguas de brilho subindo, pulsando devagar, motas de ouro subindo e uma luz dourada fraca; some quando ele sai da fúria (libertar). Break (feito): no começo (break_inicio 0-3) as veias de ouro sobrecarregam e falham, piscando, com faíscas espirrando do peito; no quadro 4 ele cai de joelho e crava o tridente: quadro de impacto dourado, clarão, linhas radiais, o poder do pergaminho se estilhaça em cacos de luz dourada 3D, "BREAK!" dourado e a moldura do painel pisca; a água espirra onde o joelho bate e no pé do tridente, onda de choque no chão, tremor; as veias apagam. Ajoelhado (break): as veias falham de vez em quando (lampejo e faíscas), gotas de ouro escorrem do peito e caem até o chão, o corpo goteja água. A aura da fúria some enquanto ele está em Break. Libertar / cena final (feito): HUD some, faixas de cinema, a câmera fecha centralizada no Rei e a cena escurece. Purificação 1-6 (a mão crava no peito e puxa): raios roxos do Nihil estalam do pergaminho para o corpo, cada vez mais fortes e frequentes; fumaça roxa escapa; as veias de ouro pulsam e falham a cada raio (o ouro brigando com o roxo); o tremor cresce. Quadro 7 (o pergaminho solta): quadro de impacto roxo, clarão branco, linhas radiais, soco de zoom, anéis e onda na água do chão; o pergaminho (o mesmo do cristal da câmara da Matriarca, pergaminho_rolo.png) voa do peito girando e fica flutuando na frente dele, preso por raios roxos que se rompem, estala e se desfaz em pó roxo com cacos e clarão lilás. Sem as veias (10-16) a fumaça roxa que sobra sai do corpo e some. Transformação: no sol amarelo chapado da folha (4-5) um clarão branco forte; um feixe de luz desce do alto atrás dele (ele aparece dentro da luz), o chão em volta fica dourado e brilhos de ouro sobem enquanto a cura desce pelo corpo; anel dourado no fim. Depois (Rei são): a câmera volta, as faixas saem e a HUD retorna; o Rei são faz primeiro a animação parada (idle) uma vez inteira e depois fica em loop na confuso (olhando de um lado para o outro), que também é para onde ele volta depois de levar golpe. Entrada (feito): a arena escurece (HUD some, faixas de cinema), a água do chão treme em respingos, o ouro corre pelo chão até o lugar dele e ele surge da escuridão (começa quase preto e clareia). Então a animação: ergue o tridente, gira e crava no chão (quadro 4: respingos, esguichos, faíscas e onda de choque na água, tremor), o peito acende (quadros 8 e 12: luz, faíscas e anel dourado) e ele ruge (14: congelada curta, linhas radiais douradas, anéis de som, ondas na água, tremor forte). No quadro 16 entra o cartão "REI TRITÃO / Senhor das Marés" em dourado e azul-mar, com o busto pintado da forma corrompida (rei_busto.png, recortado da referência de 3 poses). O cartão de título de chefe (_titulo_chefe) aceita cores; sem cores fica o lilás da Matriarca. Recomeçar a cena (0 / Tab) libera a cena antiga na hora (EscalaBatalha.trocar_cena), para nenhum efeito pendente acordar sem árvore. Demais efeitos: um por vez.','Em andamento'),
 ('bandido_chefe','Chefe dos Bandidos','Guerreiro','Nenhum','Elite opcional · tem Break','Saca a espada e dá um corte largo em arco (quadro 5).',
  'Miniboss. A HUD e os cards somem durante o ataque. Super corte seco em meia-lua de aço 3D: nasce encaixado no arco do sprite (quadro 5), forma de cima para baixo, cresce até a ponta cair no herói e continua, atravessando o herói até sair da tela; quadro de impacto vermelho, faíscas, lascas de aço, poeira, tremor forte e empurrão.','Feito'),
 ('matriarca_cristalina','Matriarca Cristalina','Guerreiro','Metade cristal: Terra','Chefe da geoda · duas metades (orgânica e cristal)','Ergue a cauda de cristal e varre em arco roxo (quadro 7); ataque de 19 quadros.',
  'Pinças: meia-lua roxa de cristal 3D encaixada no arco do sprite (quadro 7), cresce até o herói e continua até sair da tela; quadro de impacto roxo, estilhaços de cristal 3D, faíscas e tremor forte. Ferroada: o ferrão de cristal recortado do sprite dispara da cauda até o herói com rastro roxo, crava e paralisa (herói travado tremendo, faíscas lilás). Teia (atraso, sem impacto): fitas de seda 3D saem do leque em curvas abertas até o herói, algumas cravam no chão; ao atingir, saia de fios presa no chão e fitas enrolando o herói em espiral num casulo translúcido (ele aparece dentro); herói preso e lento (LENTO), o casulo rasga em fiapos. Invocar filhotes (fase 1: chama 2 crias e faz renascer os cristais quebrados; fase 2: só as crias): o bulbo da cauda pulsa e estoura num feixe de luz ao teto; 2 aliados sorteados (aranha, aranha de cristal, escorpião, escorpião de cristal) ocupam os slots dos cristais: aranhas caem penduradas num fio de teia, escorpiões saem do chão com a animação emergir. Chuva de Cristais (a ultimate dela, com cutscene: câmera vai até ela, close com a frase, corte seco; área): crava as pinças no chão, rachaduras lilás correm até cada herói com espinhos no caminho, feixe de cristais 3D explode sob cada um, estoura e cristais pontudos chovem do alto cravando no chão. Fase 2 / Fúria (cutscene): grito com anéis e linhas radiais, ela quebra os 2 cristais da arena e absorve a energia deles; depois os cristais do corpo brilham e pulsam como um coração, e todos os golpes (menos chamar as crias) ganham extras: estouro de luz antes, eco do arco nas Pinças, anel de espinhos na Ferroada, casulo de cristal na Teia e segunda onda na Chuva. Break: a casca de cristal racha e estoura (BREAK! dourado, cacos, HUD pisca); quebrada, fica tonta soltando lascas. Derrota (cutscene): os cristais do corpo acendem juntos em câmera lenta e se partem num clarão lilás; os cristais da arena estouram, as crias fogem para as frestas e ela desaba. Entrada (cutscene): sai do escuro, guincho com anéis, os cristais da câmara pulsam mais forte e entra o título pintado, na cena TesteChefeMatriarca.','Feito'),
]
for i, e in enumerate(chefes, 1):
    f = ficha(i, *e)
    H.extend(f if isinstance(f, list) else [f])

doc.build(H, onFirstPage=rodape, onLaterPages=rodape)
print('ok')
