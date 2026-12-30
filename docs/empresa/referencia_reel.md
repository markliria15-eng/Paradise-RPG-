# Referência: reel DhgBY7AuEAm ("Criei um RPG sozinho em 1 mês"), 42,8 s

Análise do vidIQ, resumida:

- **Estilo:** ARPG 3D estilizado (anime/Ghibli/Genshin), câmera isométrica de cima a média distância, provavelmente Unity ou Unreal com cel/toon shading e texturas pintadas à mão.
- **Personagem:** modelo 3D anime, cabeça um pouco maior, silhueta esbelta, cabelo branco, roupa escura em camadas. A corrida é fluida, sem deslizar os pés, e a transição para o ataque é rápida.
- **Combate:** golpe horizontal leve com rastro de espada. Números de dano estilizados e barra de vida sobre o monstro.
- **Telégrafos:** retângulos e cones vermelhos/laranja no chão que enchem antes do golpe do inimigo.
- **Habilidades:** rastro curvo com raios amarelos, onda de choque com cristais saindo do chão, lobo companheiro avançando com rastro espectral, espada que vira fogo com brilho próprio e brasas.
- **Faixa de interface:** banner translúcido no topo com o nome da técnica e anúncio de região com tipografia elegante.
- **Interação com o cenário:** grama que dobra e é cortada em partículas, água com ondas e espirros quando passa alguém, vasos e arbustos destrutíveis.
- **Chefe:** golem de pedra com runas emissivas. Golpe no chão com rachaduras, hitstop e tremor de câmera.
- **Ambientação:** água translúcida com espuma, iluminação volumétrica (god rays), sombras dinâmicas das árvores, bloom e color grading em tons pastel quentes. Ambientes noturnos/corrompidos com luz arroxeada e partículas no ar.
- **Som:** SFX nítidos de impacto e falas dubladas nas habilidades.

O que a análise aponta como "cara de profissional":
- direção de arte consistente;
- game feel/juice;
- telégrafos legíveis;
- áudio encorpado.

Os 10 pontos que ela sugere copiar:
1. grama, água e props interativos;
2. telégrafos;
3. rastro de arma;
4. números de dano animados;
5. shader de água com espuma;
6. hitstop, flash e tremor;
7. bloom, color grading e luz volumétrica;
8. HUD elegante;
9. pet companheiro ativo;
10. voz e SFX encorpados com passos por superfície.


## Reels de técnicas enviados pelo dono em 2026-12-29 (vistos no navegador, sem crédito)

Lição comum: não pedir "deixa realista"; dar o nome técnico de cada camada, uma por vez.
- DhgBDPFoxfj, Dhc1xVjyRaA (mesma lista de 12): ruído procedural, mapa de normais, rugosidade, oclusão de ambiente, céu HDRI, sombras suaves, reflexo planar, dispersão de luz, partículas, luz volumétrica, desfoque de movimento, correção de cor. A correção de cor do rally **mantém o carro verde saturado**: contraste e temperatura, não tirar cor.
- DhdfuULBVOs (piratas): ondas de Gerstner, flutuação, espuma nas cristas, PBR, tecido, instanciamento, absorção pela profundidade, nuvem ray marching, chuva GPU, raio fractal, fratura Voronoi, cinemática inversa.
- DhgH3p0AoPw (herói voando): geometria procedural, personagem com esqueleto, capa com tecido, PBR, neblina volumétrica, chuva, chão molhado refletindo as luzes.
- DhiF8gYhTMB (floresta, 7 passos; 5 a 7 escondidos): formas de verdade, materiais, luz do céu com sombras macias, névoa em camadas ("cada camada some um pouco").
- Dhik1XyKUs5 (pipeline 3D): Blender MCP, skill com o manual do processo, retopologia, meshoptimizer/glTF Transform, PBR completo, só modelos com licença para jogo.
- DhRFJQ0B5Ef: alternativa aberta ao Higgsfield (ComfyUI, FLUX, Colab). Para divulgação, não para o jogo. "Grátis" não confirmado.
- Dhe_yZ9RY1v (som): sons reais do Openverse com licença, lista segundo a segundo, cada som no quadro do evento.
- DhdQWISRXGr (10 repositórios): Jolt, Terrain3D, Effekseer, Voxel Tools, Recast; os outros 5 escondidos. Para o Paradise 2D só o Effekseer (efeitos) interessa, e instalar exige ok do dono.
- DhhEDQYqKc_ (5 técnicas): game feel, câmera dinâmica, árvore de comportamento, dificuldade adaptativa, object pooling + LOD. **Feito no ciclo 1b.**

- PDF "7 passos floresta 3D" (filmes-3d-link.vercel.app, do DhiF8gYhTMB): 0 base feia de propósito; 1 formas de verdade (galhos em 3 níveis, instancing, versões leves ao longe); 2 materiais (ruído 3D, musgo na base e em cima, folha translúcida contra a luz); 3 luz do céu (28 renders de pontos fixos do céu, média, zênite mais forte); 4 névoa por raymarching (densa no chão e nos vales, limpa perto da câmera, cor do céu); 5 vento no vertex shader (base presa, rajada lenta + tremor, fases diferentes, troncos grossos parados, discreto); 6 lente (28 passadas num círculo de 2 cm = profundidade de campo; espalhar por meio quadro = desfoque de movimento; câmera na mão sem tremor); 7 revelação (AgX, contraste leve, sombras frias, vinheta, bloom, grão fino; comparar com o sem correção). Prompt de revisão: 6 instantes, 3 problemas que denunciam computador, corrigir só o primeiro, antes e depois.
- DhirvkvP34P (legacyelemental, citando @ezectech): mesma lista em 18 comandos, um por vez (soma bump mapping, refração da água, instancing, profundidade de campo e bloom). Aviso importante: o resultado ficou PESADO (535 draw calls e 2,9 milhões de triângulos por quadro). Regra para o Paradise: cada efeito novo mede FPS no celular antes de entrar; preferir material compartilhado (um só para 1.320 plantas, como o vento) para o Godot juntar os desenhos.
