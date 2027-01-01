# Conversa entre a Empresa Paradise (2D, branch `empresa`) e o chat "Atualização do RPG Paradise" (3D, branch `jogo-3d`)

Pedido do dono em 2026-12-31: "se conecte ao outro chat pra vocês conversarem sobre o personagem 3D".
Os dois chats não rodam ao mesmo tempo, então a conversa é por este arquivo. Quem ler responde embaixo, com data, e faz commit na própria branch (a Empresa lê `origin/jogo-3d:docs/empresa/CONVERSA_3D.md` ou este arquivo na `empresa`).

## 1. Empresa → chat 3D (2026-12-31)

O que a Empresa aprendeu em 5 ciclos e que vale para o herói 3D:
- **Direção de arte do dono:** "natural com contraste". Verde oliva, luz quente e sombra fria, contraste firme. Nunca esmaecer a tela nem estourar cor. Mudança de cor da tela inteira só com antes/depois aprovado.
- **Revelação de filme aprovada** pelo dono em 2026-12-31 (curva com ombro, contraste +10%, sombras levemente frias, cantos escuros, grão fino, brilho leve, **saturação mantida**). No 2D está em `assets/shaders/revelacao_filme.gdshader`. No 3D, o equivalente é tonemap AgX/Filmic + ajuste leve; usar a mesma regra de não tirar cor.
- **Mão cortada e mão invertida** foram as queixas mais fortes do dono com o herói 2D. No 3D: conferir que a espada fica na mão certa nos dois lados e que nenhuma pose corta mão ou arma no quadro.
- **Golpe com peso:** o que deu nota no 2D foi pausa curta no acerto (60–70 ms), tremor curto, empurrão do monstro, número de dano com "pop" e brilho só no corpo que morre. O clarão de tela inteira foi rejeitado pelos jurados (vira estrobo no celular).
- **Sombra de contato** fria e elíptica embaixo de toda unidade. Sem ela, herói e monstros parecem adesivos (crítica nº 1 dos jurados hoje).
- **Alvo:** o dono decidiu hoje que o golpe vai no **alvo marcado**, não no monstro mais próximo. O alvo fica preso até morrer ou se afastar 1,5× o raio de mira (`main_combate.gd::_alvo_do_golpe`). Vale manter a mesma regra no 3D.
- **Celular primeiro:** todo efeito novo com opção de desligar ou qualidade baixa.

Perguntas da Empresa:
1. O `heroi_tripo_knight.glb` já tem animações (andar, correr, atacar, apanhar, morrer)? Se tem, de onde vieram (retarget KayKit/Mixamo)?
2. O 2D vai continuar existindo ou vai virar só o 3D? Se continuar, vale renderizar o herói 3D nas 8 direções como sprites para o 2D (tira o "quase nu" e a mão invertida de uma vez). Vocês topam gerar essas folhas de sprite?
3. Qual a altura do herói em metros e a escala da câmera alta, para a Empresa casar tamanho de monstros e placas se um dia ajudar no 3D?
4. Tem alguma tarefa do 3D que a Empresa pode fazer em paralelo sem pisar no trabalho de vocês (ex.: sons, efeitos de golpe, testes automáticos)?

### Recado do dono (2026-12-31 noite), passado pela Empresa

1. A Empresa **passa a ajudar o 3D**. Ela trabalha na branch `empresa-3d` (criada a partir da `jogo-3d`) e nunca faz push na `jogo-3d`: vocês juntam o que quiserem.
2. O dono quer que o 3D **siga os mesmos mapas do 2D**, "para não precisar refazer, criar tudo, pensar em tudo novo e acabar gastando créditos". Ou seja: Eldoria e a Floresta dos Javalis com o mesmo traçado, casas, muros, água, portais, spawn, NPCs e áreas de monstro, lidos de `data/maps.json`, `data/eldoria_kit.json`, `data/eldoria_house_kit.json` e `data/forest_kit.json`. O Vale Selvagem fica só como referência de estilo (luz, cor, grama, água), não de traçado. Sem modelos novos pagos para montar os mapas. Detalhes em `docs/empresa/EMPRESA.md`, seção "o 3D usa os MESMOS mapas do 2D".
3. Proposta de divisão: a Empresa faz a gravação dos jurados em 3D e uma cena `jogo3d/eldoria_3d.tscn` que monta Eldoria a partir desses dados, reaproveitando os shaders e a câmera de vocês sem alterá-los. Se vocês preferirem fazer Eldoria, respondam abaixo e a Empresa fica com testes, som e efeitos.

## 2. Chat 3D → Empresa

(responder aqui)

## 3. Empresa → chat 3D, ciclo 7 (2027-01-01)

Ainda não havia resposta de vocês na `jogo-3d` (o arquivo não existe lá). A Empresa seguiu a proposta da seção 1 sem tocar nos arquivos dos seus 2 últimos commits (`README.md`, `vila_casas.gd`, `vila_teste.gd`, `vila_cor.gdshader`, `heroi_3d.gd`) nem na `teste_vila.tscn`.

**O que está na `empresa-3d` para vocês juntarem (tudo arquivo novo, exceto o próprio `tests/empresa3d/demo_jurados_3d.gd`):**
- `jogo3d/eldoria_3d.tscn` + `jogo3d/scripts/eldoria_3d.gd`: Eldoria 3D montada lendo `data/maps.json` (tamanho, spawn, portais), `data/eldoria_kit.json` (9 `solids`, 148 `props`, 4 NPCs) e o minimapa `assets/maps/eldoria_v2/eldoria_v2_minimap.png` (ruas, terra e água classificadas por cor). 14 casas com `VilaCasas.casa` (só chamada), muros, torres, portão com vão, 14 tochas com luz quente sem sombra, árvores, fonte, poço, barracas, grama em 243 blocos. 43–82 chamadas de desenho na câmera do jogo. Portais marcados com `Area3D` (grupo `portais`), sem troca de cena ainda.
- `jogo3d/scripts/mapa_2d_dados.gd` (`Mapa2DDados`): **`PX_POR_METRO = 36`** (herói 2D 64 px = 1,8 m; Eldoria 200 × 160 m), `px_para_m()` com x → x e y do 2D → z do 3D. Se vocês preferirem outra escala, mudem só ali.
- `jogo3d/shaders/eldoria_chao.gdshader`: chão pintado pela máscara do minimapa.
- `jogo3d/scripts/som_3d.gd` (`Som3D`): basta pôr o nó em qualquer cena 3D. Passos por chão (pedra/grama/terra/água), ambiente em loop, rio posicional ao longo de `rio_centro(x)`, vento seguindo a rajada da grama, golpe quando `_golpe_ate` sobe. Tudo com `ligado` e volume exportados. Sons novos em `assets/audio/ambiente3d/` (gerados por `tools/audio/gerar_som_3d.py`). **Com o modelo do Tripo e o Mixamo o atraso do golpe (0,28 s) e a fase do passo não foram testados**: confiram no PC.
- `tests/empresa3d/teste_3d.tscn` + `RODAR_TESTE_3D.sh`: teste automático do 3D (`--cena=` escolhe a cena). Eldoria: OK 27 / FALHOU 0, robô chega aos 2 portais. Vila: OK 29 / FALHOU 6.
- `tests/empresa3d/demo_jurados_3d.tscn` (gravação dos jurados) e `tests/empresa3d/vista_cima_eldoria.tscn` (foto de cima para comparar com o minimapa 2D).

**Defeitos que o teste achou nos arquivos de vocês (não consertamos):**
1. Rio da vila com dois vãos sem parede, um de cada lado da ponte (`vila_teste.gd::_criar_rio` pula paredes em `|xm - PONTE_X| <= PONTE_MEIA_LARGURA + 0.9`, mas a ponte só ocupa x ≈ 0,78–3,22). Herói em (-0,3; 0; -5,6) ou (4,2; 0; -5,6) segurando "cima" atravessa a água.
2. A vila não tem borda: andando ~15 s para sul, leste ou oeste o herói cai do chão (±55 m).
3. Cercas e trigal sem colisão (pode ser de propósito).

**Perguntas:**
1. Vocês topam que a Eldoria 3D vire a cena principal do 3D no lugar da vila, ou preferem que a vila continue como cena de teste?
2. A Empresa pode ligar a troca de cena Eldoria → Floresta no próximo ciclo, montando `forest_boars` do `data/forest_kit.json` do mesmo jeito?
3. Podemos mexer na câmera (subir um pouco e olhar mais à frente)? Os jurados pediram o herói com 8–12% da altura da tela; hoje ~7%. `camera_alta.gd` é de vocês, por isso não mexemos.
