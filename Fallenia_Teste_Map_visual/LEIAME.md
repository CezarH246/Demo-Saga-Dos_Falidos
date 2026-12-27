# Fallenia — Teste Visual de Batalha

Cena de teste do visual de batalha (HD-2D) da demo **Saga dos Falidos**: HUD, animações dos heróis e efeitos (3D + pixel art) das habilidades.

## Como baixar e rodar

1. **GitHub Desktop** — instale em <https://desktop.github.com> e entre com sua conta.
2. **Clonar** — `File → Clone repository` → aba **URL** → cole
   `https://github.com/CezarH246/Demo-Saga-Dos_Falidos` → escolha uma pasta → `Clone`.
   (O repositório é público: não precisa de convite para baixar.)
3. **Branch** — no topo do GitHub Desktop, em `Current branch`, escolha **`Visual_Teste`**.
   É nela que está o teste visual; as outras branches (`main`, `Cezar`, `guilherme`) são outras partes do projeto.
4. **Godot** — instale a mesma versão usada no projeto (**4.8**, versão padrão, não precisa da .NET).
5. **Importar** — no gerenciador de projetos do Godot: `Importar` → selecione
   `Fallenia_Teste_Map_visual/project.godot` (o desta pasta, **não** o da raiz do repositório) → `Importar e editar`.
6. **Primeira abertura** — o Godot reimporta todos os arquivos; pode levar alguns minutos. Avisos no console nessa hora são normais.
7. **Rodar** — abra `cenas/batalha/TesteEfeitos.tscn` (ou `TesteInimigos.tscn`) e aperte **F6** (roda a cena aberta).

### Atualizar depois

No GitHub Desktop, com a branch `Visual_Teste` selecionada: `Fetch origin` → `Pull origin`.

## Cenas de teste

| Cena | Para quê |
|---|---|
| `cenas/batalha/TesteEfeitos.tscn` | Habilidades, defesas e ultimates dos heróis |
| `cenas/batalha/TesteInimigos.tscn` | Ataques dos inimigos contra os heróis, um inimigo por vez |

### Controles da cena de inimigos

Um inimigo por vez na luta (18 inimigos comuns; os chefes entram depois).

| Tecla | O que faz |
|---|---|
| **Z / X** | Inimigo anterior / próximo |
| **1** ou **Espaço** | O inimigo ataca o herói alvo |
| **H** | Troca o herói alvo (Caesar, Guinaven, Lucratis) |
| **D / S** | (da HUD) o inimigo ataca e o herói da vez defende / toma o golpe |
| **L** | Modo leve |

## Controles da cena de efeitos dos heróis

| Tecla | O que faz |
|---|---|
| Menu de batalha | Usa as habilidades normais do herói da vez |
| **T** | Liga/desliga o modo teste (o herói continua na vez, para testar em sequência) |
| **Tab** | Troca o herói (no modo teste) |
| **D** | Um inimigo ataca e o herói da vez usa a defesa (no modo teste) |
| **1 a 5** | Habilidades avulsas de teste |
| **V** | Troca a versão dos efeitos (padrão / 3D / pixel art / mescla) |
| **L** | Modo leve, para PC sem placa de vídeo (menos efeitos) |

## Documentação

> ⚠️ Regra do projeto: **qualquer mudança** (mapas, efeitos, personagens, HUD, batalha, tudo) atualiza a documentação no **mesmo commit**. Se a mudança não tem onde ser registrada, crie um arquivo em `docs/` e liste ele aqui.

- `docs/guia_estilo_efeitos.md`: o estilo aprovado dos efeitos (pixel art + 3D, quadros de impacto, cutscene das ultimates) e o que cada kit tem. Toda habilidade nova segue esse guia.
- `docs/efeitos_3d_pendentes.md`: a especificação original, com os quadros de cada animação.
- `docs/ataques_e_efeitos.pdf`: acompanhamento dos ataques e efeitos de heróis, inimigos comuns e chefes (o que está feito e o que falta, com os quadros de cada ataque).

## Observações

- O plugin `addons/godot_ai` é só a ponte de desenvolvimento com o Claude; para quem só testa, ele não faz nada (pode mostrar avisos no console).
- Os efeitos dependem dos plugins em `addons/` (`maneki_vfx`, `godot_3d_vfx`). Se algum efeito não aparecer, confira se a pasta `addons` veio completa.
- Em PC sem placa de vídeo o jogo fica lento; use o modo leve (**L**).
