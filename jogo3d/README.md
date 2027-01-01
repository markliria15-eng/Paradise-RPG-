# Paradise 3D (branch `jogo-3d`)

Primeiro protótipo do Paradise em 3D de verdade, com câmera alta e fixa. Alvo: `docs/jogo3d/REFERENCIA_VALE_SELVAGEM.md`.
O jogo 2D não foi tocado: a cena principal (`client/scenes/mmo_launcher.tscn` → `scenes/main.tscn`) e os scripts atuais continuam iguais.

## Como abrir
- PC do Mark: `TESTAR_JOGO_3D.bat` na raiz (copia o herói do Tripo de `Downloads\Paradise3D` se ele existir, importa e abre `res://jogo3d/teste_vila.tscn`).
- Linha de comando: `godot --path . res://jogo3d/teste_vila.tscn` (`--demo` faz o herói andar sozinho por uma rota; ao gravar com `--write-movie` a rota liga sozinha).
- Andar: WASD/setas (ações `move_*` do projeto) ou o analógico esquerdo do controle.

## O que tem
| Arquivo | O que faz |
|---|---|
| `teste_vila.tscn` | cena: `WorldEnvironment` (céu procedural, SSAO, glow leve, tonemap AgX, névoa de distância), `DirectionalLight3D` com sombra suave, herói e câmera |
| `scripts/vila_teste.gd` | monta em código o chão, a grama (MultiMesh em 49 blocos de 10 m), 18 árvores, a praça com poço, o rio com margem de terra, pedras e ponte de madeira (paredes invisíveis nas margens até o herói nadar), 2 postes com `OmniLight3D` quente, bancos, pedras, o medidor de FPS e as coordenadas X/Y no topo |
| `scripts/vila_casas.gd` | peças da vila em low-poly no código: casa de enxaimel (reboco, vigas, telhado azul com telhas e cumeeira, chaminé, porta, janelas acesas com venezianas), moinho com pás girando, carroça com sacos, cerca e trigal. Cada peça é uma malha só com cor por vértice (+1 para as janelas) |
| `shaders/vila_cor.gdshader` | material único da vila; a parte da casa que fica entre a câmera e o herói abre em pontilhado |
| `scripts/camera_alta.gd` | `Camera3D` FOV 32°, inclinação 55°, distância 24 m, segue com suavização e olha um pouco à frente; nunca gira |
| `scripts/heroi_3d.gd` | `CharacterBody3D`; carrega `modelos_pagos/heroi_tripo_knight.glb` se existir (escala para 1,8 m), senão usa cápsula provisória (capuz azul-petróleo, cachecol vermelho, mochila, espada) e anel dourado no chão |
| `shaders/grama_vento.gdshader` | tufos com base presa e ponta mexendo: rajada lenta que corre pelo campo + tremor com fase por tufo; a grama abre quando o herói passa |
| `shaders/folhas_vento.gdshader` | copas balançando (mais em cima, nada no tronco) e "abrindo" em pontilhado quando ficam entre a câmera e o herói |
| `shaders/pedra_praca.gdshader` | calçamento em anéis de pedra (cinzas quentes da referência) |
| `shaders/agua_rio.gdshader` | rio: fundo escuro no meio (`#082848`), mais claro na margem, correnteza descendo, brilho do sol nas ondas e espuma recortada na beirada; roda no Compatibility do celular |
| `shaders/chao_grama.gdshader` | chão verde-oliva com manchas, embaixo da grama |

## Pasta `modelos_pagos/`
Fica fora do Git (`.gitignore`): o repositório é público e os modelos do Tripo são pagos.
- `heroi_tripo_knight.glb`: herói do Tripo (esqueleto Mixamo de 65 ossos, pose A).
- `animacoes/parado.fbx`, `andar.fbx`, `correr.fbx`, `golpe_espada.fbx`: Mixamo (conta do Mark), FBX sem pele no X Bot, 30 fps, andar/correr "no lugar". A licença do Mixamo permite usar no jogo, mas não redistribuir os arquivos soltos: por isso ficam fora do Git.
- `scripts/retarget_mixamo.gd` converte as animações para o esqueleto do Tripo quando o herói carrega (giro de cada osso no espaço do mundo + correção pose A → pose T) e o `heroi_3d.gd` troca parado/andar/correr pela velocidade e golpeia com Espaço ou a tecla 1. Shift anda devagar.

## Medidas (2026-12-30, gravação 1280×720)
- Grama medida na tela: média `#53611c` (alvo `#485818`…`#687828`). Praça `#827874` (alvo `#786868`/`#887878`).
- 23 891 tufos (~5/m²); na tela: 112–125 chamadas de desenho e 117–137 mil triângulos.
- FPS na nuvem: 5–6, mas é renderização por software (llvmpipe, 2 CPUs) e não vale para o celular. **FPS no celular ainda não medido.**
- O celular usa o renderizador Compatibility (`gl_compatibility`), que **não tem SSAO**: lá a sombra no pé da grama é falsa (escurecimento no shader). No PC (Forward+) o SSAO funciona.
