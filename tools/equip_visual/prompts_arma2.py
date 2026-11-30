"""Pedido da arma redesenhada no corpo de roupa de baixo, com a mao que segura pintada de amarelo (ponto de encaixe).
Uso: python3 prompts_arma2.py <classe> <folha>"""
import sys
cl, folha = sys.argv[1], sys.argv[2]
corpo, cor_corpo, fundo = ('CIANO', '#00FFFF', 'magenta chapado #FF00FF') if cl == 'arqueiro' else ('MAGENTA', '#FF00FF', 'verde chapado #00FF00')
arma = {'guerreiro': ('a espada e o escudo', 'a espada', 'O escudo fica preso no OUTRO braco e cobre a mao desse braco.'),
        'maga_de_fogo': ('o cajado', 'o cajado', ''),
        'arqueiro': ('o arco, a flecha e a aljava com flechas', 'o arco', 'A aljava fica nas costas presa por uma alca. Quando um braco esta esticado para o lado, o arco fica em pe na mao desse braco e a outra mao puxa a corda com a flecha apontando para o mesmo lado.')}[cl]
queda = ''
SEGURA = {'guerreiro': 'A espada fica SEMPRE inteira, segurada pelo cabo por uma das maos do personagem da imagem 1, com a lamina saindo da mao na direcao do antebraco.',
          'maga_de_fogo': 'O cajado fica SEMPRE inteiro e em pe, segurado pelo meio por uma das maos do personagem da imagem 1.',
          'arqueiro': 'O arco fica SEMPRE inteiro, segurado pelo meio por uma das maos do personagem da imagem 1.'}
if folha == 'morte':
    queda = f' Nos quadros em que o personagem cai, {arma[1]} cai inteiro no chao ao lado do corpo (sem mao amarela).'
if folha == 'ataque' and cl != 'arqueiro':
    queda = f' Nos quadros de ataque, {arma[1]} acompanha o movimento do braco que golpeia.'
print(f"Crie uma imagem: redesenhe a sprite sheet de pixel art da imagem 1 EXATAMENTE na mesma grade (5 colunas x 3 linhas, mesmas posicoes das celulas, mesmo tamanho, "
      f"mesmas poses do corpo da imagem 1, sem mudar nenhum braco nem mao). Coloque no personagem {arma[0]} com o mesmo desenho da imagem 2 (a imagem 2 serve so de modelo do desenho, nao da pose). "
      f"{SEGURA[cl]} {arma[2]}{queda} "
      f"Pinte a MAO que segura {arma[1]} de AMARELO chapado #FFFF00 (a mao inteira, fechada em volta do cabo) e todo o resto do personagem (pele, rosto, cabelo, calcao, braco) de {corpo} chapado {cor_corpo}, "
      f"cores lisas sem sombra e sem detalhe. Resultado: so {arma[0]} coloridos normais, a mao amarela e o corpo como silhueta lisa. Fundo {fundo} puro, sem texto, sem bordas.")
