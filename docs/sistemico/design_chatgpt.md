# Sistema sistêmico — proposta do ChatGPT (texto original)

> Documento de ideias gerado pelo ChatGPT em 2026-12-07. A versão revisada e o que foi implementado ficam em PLANO.md.

PARADISE RPG — Sistema de Estados, Elementos e Interações Emergentes

Documento de Game Design — Sistema Sistêmico Ambiental (SSA v1.0)

O objetivo é transformar Paradise RPG em um mundo onde elementos, criaturas, objetos, clima e personagens obedecem às mesmas leis naturais. O mundo não deve apenas reagir ao jogador: deve reagir a si próprio.

Uma aranha não precisa ter uma programação especial para envenenar um lago. Ela produz veneno, o veneno contamina a água, um animal bebe dessa água e fica envenenado. Cada sistema conhece suas próprias regras, e a combinação delas produz acontecimentos não roteirizados.

O princípio central será:

Elemento → Alteração ambiental → Exposição → Estado → Comportamento → Nova alteração ambiental.

Planejamento dos três blocos

Recurso
	
Início
	
Intermediário
	
Final

Combinações elementais
	
Sim
	
Expandidas
	
Completas

Superfícies dinâmicas
	
Sim
	
Expandidas
	
Persistência controlada

Propagação de fogo
	
Básica
	
Por materiais
	
Influenciada pelo clima

Reações de inimigos
	
Básicas
	
Inteligentes
	
Contextuais

Animais na cidade
	
—
	
Sim
	
Ecossistema

Transferência de substâncias
	
—
	
Sim
	
Completa

Objetos interativos
	
Básicos
	
Sim
	
Integrados à economia

Clima sistêmico
	
Básico
	
Parcial
	
Completo

Economia dinâmica
	
—
	
—
	
Sim

Espírito de luz
	
—
	
—
	
Integrado

Cada bloco é cumulativo. O programador não deve substituir o sistema anterior, apenas acrescentar estados, propriedades, materiais e regras à mesma estrutura.

BLOCO 1 — INÍCIO

Fundação elemental e ambiental

O primeiro bloco deve fazer Eldoria e a Floresta parecerem vivos, utilizando principalmente os elementos, efeitos visuais, inimigos e cenários que já existem.

Não será necessário criar novos sistemas complexos de inteligência artificial, inventário ou economia nesta etapa.

1.1 — Estados das entidades

Todos os estados abaixo podem ser utilizados por jogadores, NPCs, animais e monstros, respeitando as propriedades físicas de cada entidade.

Danos percentuais são calculados sobre o HP máximo, e alterações de atributos são calculadas sobre o atributo base.

Estado
	
Duração
	
Efeito
	
Representação visual

Molhado
	
15 s
	
Dano elétrico ×2
	
Gotas azuis

Em chamas
	
6 s
	
−1% HP/s
	
Pequenas chamas no corpo

Envenenado
	
12 s
	
−0,6% HP/s
	
Partículas verdes

Resfriado
	
6 s
	
Velocidade −25%
	
Partículas azul-claro

Congelado
	
2 s
	
Impede movimento e ataques
	
Camada de gelo

Atordoado
	
1,5 s
	
Impede ações e movimento
	
Faíscas sobre a cabeça

Oleoso
	
20 s
	
Queimadura recebida causa 50% mais dano
	
Brilho amarelado

Enlameado
	
10 s
	
Velocidade −20%
	
Manchas marrons nos pés

Aquecido
	
10 s
	
Bloqueia uma aplicação de resfriamento
	
Partículas alaranjadas

Eletrificado
	
3 s
	
−0,5% HP/s
	
Descargas elétricas pequenas

Total: 10 estados, incluindo os equivalentes aos quatro efeitos que já estão implementados.

Regras de acumulação

O mesmo estado não acumula infinitamente; uma nova aplicação renova sua duração.

Estados diferentes podem coexistir, desde que não sejam incompatíveis.

Molhado e Em chamas se anulam conforme a tabela de interações.

Penalidades acumuladas de velocidade não podem ultrapassar 50%, exceto imobilizações.

Congelamento e atordoamento geram 4 segundos de resistência a novas imobilizações após terminarem.

Imunidades devem ser propriedades da entidade, nunca condições espalhadas pelo código usando nomes de monstros.

1.2 — Superfícies ambientais

Para manter o desempenho no Android, a simulação deve trabalhar com células lógicas, não com a física individual de cada gota ou partícula.

Uma célula corresponde inicialmente a 1 tile de terreno.

Superfície
	
Tamanho inicial
	
Duração
	
Origem
	
Desaparecimento

Água
	
2×2 tiles
	
40 s
	
Chuva, magia, recipientes
	
Evaporação ou congelamento

Óleo
	
2×2 tiles
	
60 s
	
Barril ou frasco quebrado
	
Ignição ou expiração

Veneno
	
2×2 tiles
	
25 s
	
Aranhas, sapos e magia
	
Diluição ou expiração

Gelo
	
2×2 tiles
	
20 s
	
Magia de gelo sobre água
	
Calor ou derretimento

Fogo
	
1×1 tile
	
8 s
	
Magia, tochas, raio
	
Água ou fim do combustível

Lama
	
2×2 tiles
	
45 s
	
Água sobre terra
	
Secagem

Grama queimada
	
1×1 tile
	
90 s
	
Incêndio sobre vegetação
	
Regeneração visual

Água eletrificada
	
Até 6 tiles
	
3 s
	
Raio atingindo água
	
Dissipação elétrica

Lagos e rios naturais são terrenos permanentes e não entram na contagem de poças temporárias.

1.3 — Propriedades dos materiais

Em vez de programar uma reação específica para cada objeto, os elementos do mapa devem possuir propriedades compartilhadas.

Material
	
Inflamável
	
Absorve água
	
Condutor elétrico

Grama seca
	
Sim
	
Sim
	
Não

Grama molhada
	
Não, enquanto molhada
	
Sim
	
Não

Madeira
	
Sim
	
Sim
	
Não

Pedra
	
Não
	
Não
	
Não

Metal
	
Não
	
Não
	
Sim

Terra
	
Não
	
Sim
	
Não

Água
	
Não
	
—
	
Sim

Óleo
	
Sim
	
Não
	
Não

Gelo
	
Não
	
Não
	
Não

Carne e tecido
	
Combustibilidade limitada
	
Sim
	
Quando molhados

Assim, árvores, barris, móveis, armaduras e futuras construções poderão interagir com o sistema sem receber regras individuais.

1.4 — Tabela de interações elementais
Matriz elemental básica
* Depende da intensidade ou das condições especificadas nas regras abaixo.

ID
	
SE
	
+
	
ENTÃO

R01
	
Entidade
	
Água
	
Aplica Molhado por 15 s

R02
	
Entidade em chamas
	
Água
	
Extingue queimadura e aplica Molhado

R03
	
Entidade molhada
	
Fogo
	
Dano direto ×0,5; remove Molhado e não incendeia nesse contato

R04
	
Entidade molhada
	
Raio
	
Dano ×2 e atordoamento de 1,5 s

R05
	
Entidade molhada
	
Gelo
	
Congela por 2 s, consumindo Molhado

R06
	
Entidade seca
	
Gelo
	
Aplica Resfriado por 6 s

R07
	
Entidade resfriada
	
Novo ataque de gelo
	
Congela por 2 s

R08
	
Entidade congelada
	
Fogo
	
Remove congelamento e aplica Molhado

R09
	
Entidade oleosa
	
Fogo
	
Queimadura com dano ×1,5; consome óleo

R10
	
Óleo no chão
	
Fogo
	
Converte a área de óleo em fogo

R11
	
Grama seca
	
Fogo
	
Cria uma célula de fogo

R12
	
Fogo
	
Material inflamável adjacente
	
Propaga 1 tile a cada 2 s

R13
	
Água no chão
	
Fogo
	
Extingue fogo na célula

R14
	
Água no chão
	
Gelo
	
Converte água em gelo

R15
	
Gelo no chão
	
Fogo
	
Converte gelo em água

R16
	
Água no chão
	
Raio
	
Eletrifica até 6 células conectadas

R17
	
Entidade
	
Água eletrificada
	
Aplica Molhado e Eletrificado; atordoa no primeiro contato

R18
	
Entidade
	
Poça de veneno
	
Aplica Envenenado

R19
	
Veneno no chão
	
Água suficiente
	
Neutraliza a poça e consome igual volume de água

R20
	
Água
	
Terra
	
Forma lama

R21
	
Entidade
	
Lama
	
Aplica Enlameado

R22
	
Entidade
	
Óleo
	
Aplica Oleoso

R23
	
Entidade em movimento
	
Gelo no chão
	
Desliza até 0,75 tile na direção do movimento

R24
	
Vento
	
Fogo no chão
	
Favorece a próxima propagação na direção do vento

R25
	
Vento forte
	
Poça de água pequena
	
Desloca a poça 1 tile, se houver espaço

R26
	
Chuva
	
Fogo exposto
	
Extingue após 3 s de chuva contínua

R27
	
Chuva
	
Entidade exposta
	
Aplica Molhado após 5 s

R28
	
Entidade próxima de fonte de calor
	
Exposição por 3 s
	
Aplica Aquecido

R29
	
Entidade aquecida
	
Resfriamento
	
Consome Aquecido e bloqueia Resfriado

R30
	
Raio forte
	
Material inflamável seco
	
Produz fogo

R31
	
Vento forte
	
Entidade molhada
	
Reduz em 5 s a duração de Molhado

Total: 31 regras sistêmicas no primeiro bloco.

A regra de raio não deve causar descargas recursivas infinitas. Cada ataque elétrico possui um identificador único, e uma entidade só pode receber uma reação elétrica daquela descarga uma vez.

1.5 — Comportamento de NPCs e inimigos

A inteligência artificial deve considerar perigos e oportunidades ambientais utilizando um sistema simples de prioridades.

Entidade
	
Comportamento ambiental

NPCs de Eldoria
	
Evitam fogo, veneno e água eletrificada

Javalis
	
Fogem do fogo e atravessam lama se necessário

Lobos
	
Preferem terreno firme e evitam gelo

Aranhas venenosas
	
Podem atravessar veneno se possuírem resistência adequada

Sapos venenosos
	
Preferem ambientes molhados e água

Rei Javali
	
Evita perigos quando existe uma rota alternativa, mas pode atravessá-los durante ataques

Entidades em chamas
	
Procuram água próxima se o comportamento de sobrevivência permitir

Entidades congeladas
	
Interrompem ações até recuperar movimento

Prioridade geral da IA

Prioridade
	
Comportamento

100
	
Escapar de superfície letal

90
	
Procurar água quando estiver em chamas

80
	
Evitar uma superfície perigosa no caminho

60
	
Combater ou perseguir

40
	
Retornar ao território

20
	
Caminhar normalmente

A busca por água pode ser limitada a 8 tiles de distância e executada a cada 1 segundo, evitando cálculos contínuos de caminho.

1.6 — Cinco histórias emergentes do primeiro bloco

1. O javali incendiado

A Maga de Fogo erra um ataque e incendeia a grama. Um javali atravessa o incêndio, começa a queimar e foge em direção ao lago, onde apaga as chamas.

2. A tempestade mortal

Começa a chover durante uma luta contra lobos. Os lobos e o jogador ficam molhados. Uma habilidade elétrica passa a causar dano dobrado, alterando completamente o combate.

3. A armadilha de gelo

O Arqueiro atrai um javali até uma poça congelada por uma habilidade. Durante a investida, o javali desliza e passa ao lado do jogador.

4. O incêndio de Eldoria

Um barril libera óleo próximo de uma tocha. O óleo entra em contato com a fonte de fogo, incendeia o chão e ameaça uma cerca de madeira. NPCs abandonam a área até que o fogo termine ou a chuva o apague.

5. O lago envenenado

Uma aranha deixa veneno na margem do lago. A chuva produz água suficiente para diluir parte da poça, abrindo um caminho seguro que antes estava contaminado.

1.7 — Limites técnicos do primeiro bloco

Recurso
	
Limite por mapa ativo

Regiões de poças temporárias
	
32

Células dinâmicas totais
	
256

Células em chamas simultâneas
	
24

Células de uma mesma propagação
	
12

Condução por descarga
	
6

Estados por entidade
	
8

Propagações processadas por tick
	
4

Atualização ambiental
	
4 vezes/s

Atualização de dano contínuo
	
1 vez/s

Avaliação ambiental da IA
	
1 vez/s

Esses números são orçamentos iniciais de desempenho, não medições já realizadas no jogo. Devem ser validados no Android antes de aumentar os limites.

BLOCO 2 — INTERMEDIÁRIO

Transferência de substâncias, animais, objetos e comportamentos emergentes

O segundo bloco introduz uma característica fundamental dos sistemas como Dwarf Fortress: uma entidade pode transportar uma substância de um lugar para outro, mesmo sem ter consciência disso.

O fogo deixa de ser apenas um efeito de dano. O veneno deixa de existir somente durante o combate. Os animais deixam de ser apenas decoração.

Uma criatura poderá pisar em uma substância, carregá-la nas patas, contaminar outra superfície, beber, comer ou limpar o próprio corpo.

2.1 — Novos estados das entidades

Estado
	
Duração
	
Efeito
	
Representação visual

Embriagado
	
45 s
	
Precisão −25%; velocidade −15%; desvio de direção
	
Bolhas e caminhada irregular

Sonolento
	
30 s
	
Velocidade de ataque −15%
	
Olhos semicerrados

Adormecido
	
20 s
	
Interrompe ações; acorda ao receber dano
	
Animação de repouso

Assustado
	
8 s
	
Prioriza fuga; velocidade +15%
	
Expressão de alerta

Enfurecido
	
12 s
	
Dano físico +15%; defesa −10%
	
Brilho vermelho

Sujo
	
60 s
	
Higiene reduzida; sem penalidade de combate
	
Manchas no corpo

Ensanguentado
	
30 s
	
Pode deixar rastros detectáveis
	
Pequenas manchas vermelhas

Perfumado
	
60 s
	
Alcance de detecção por olfato ×1,5
	
Partículas discretas

Coberto de fuligem
	
30 s
	
Sem penalidade direta de combate
	
Manchas escuras

Corroído
	
15 s
	
Defesa física −15%
	
Partículas esverdeadas

Sufocado
	
Enquanto exposto + 2 s
	
−1% HP/s; velocidade −20%
	
Animação de tosse

Revigorado
	
20 s
	
Regeneração de stamina +20%
	
Brilho discreto

Saciedade
	
120 s
	
Reduz prioridade de procurar comida
	
Ícone somente no HUD

Desidratado
	
Até beber
	
Regeneração de stamina −20%
	
Ícone de sede

Faminto
	
Até comer
	
Regeneração de stamina −15%
	
Ícone de fome

Os estados de fome, sede e saciedade devem ser aplicados inicialmente aos animais e NPCs. Não recomendo obrigar o jogador a comer e beber constantemente nesta etapa, pois isso mudaria o estilo do RPG para sobrevivência.

2.2 — Sistema de substâncias aderidas

Cada entidade terá um registro simplificado das substâncias em contato com seu corpo.

Região lógica
	
Capacidade máxima
	
Formas de exposição

Pés ou patas
	
20 unidades
	
Caminhar sobre superfícies

Corpo
	
40 unidades
	
Ataques, chuva, quedas

Boca
	
10 unidades
	
Beber, comer, lamber

Equipamento
	
20 unidades
	
Contato com substâncias

Não é necessário simular anatomia detalhada. Essas quatro regiões são suficientes para criar centenas de combinações.

Transferência de substâncias

Ação
	
Quantidade transferida

Pisar em uma poça
	
5 unidades para os pés

Caminhar sobre chão limpo
	
1 unidade a cada 2 tiles

Lamber a pata
	
Até 5 unidades dos pés para ingestão

Beber água ou bebida
	
10 unidades ingeridas

Contato com ataque líquido
	
10 unidades para o corpo

Entrar em água limpa
	
Remove 5 unidades de sujeira por segundo

Tocar objeto contaminado
	
Transfere até 5 unidades

A transferência deve sempre diminuir a quantidade na origem. Isso impede a multiplicação infinita de substâncias.

Exposição e dose

Substância ingerida
	
Dose de ativação
	
Resultado

Água limpa
	
10 unidades
	
Reduz sede

Álcool
	
10 unidades
	
Embriagado

Veneno
	
5 unidades
	
Envenenado

Alimento
	
10 unidades
	
Saciedade

Água contaminada
	
Conforme concentração
	
Pode aplicar Envenenado

Criaturas pequenas terão um multiplicador de exposição maior, definido pelo atributo body_mass_factor.

Exemplo de valores:

Tamanho
	
Fator de massa
	
Exposição relativa

Gato
	
0,4
	
2,5×

Cachorro
	
0,6
	
1,67×

Humano
	
1,0
	
1×

Lobo
	
0,9
	
1,11×

Javali
	
1,2
	
0,83×

Rei Javali
	
4,0
	
0,25×

Isso permite que um gato fique bêbado com uma quantidade de bebida muito menor que a necessária para um NPC humano, sem existir uma regra específica para gatos.

2.3 — Novas superfícies e regiões ambientais

Superfície
	
Tamanho inicial
	
Duração
	
Origem
	
Desaparecimento

Cerveja derramada
	
2×2
	
60 s
	
Caneca ou barril
	
Evaporação ou lavagem

Vinho derramado
	
2×2
	
60 s
	
Garrafa ou barril
	
Evaporação ou lavagem

Sangue
	
1×1
	
45 s
	
Criatura ferida
	
Chuva, limpeza ou secagem

Rastro de substância
	
1×1
	
15 s
	
Pés contaminados
	
Secagem

Água contaminada
	
2×2
	
45 s
	
Mistura de água e veneno residual
	
Diluição ou expiração

Ácido
	
2×2
	
15 s
	
Magia ou criatura
	
Neutralização

Fumaça
	
Até 3×3
	
8 s
	
Combustão
	
Vento ou dissipação

Vapor
	
Até 2×2
	
4 s
	
Calor sobre água
	
Dissipação

Cinzas
	
1×1
	
90 s
	
Material queimado
	
Chuva ou vento

Restos de alimento
	
1×1
	
120 s
	
Comida derrubada
	
Consumo ou decomposição

Água suja
	
2×2
	
45 s
	
Lavagem de materiais sujos
	
Diluição ou secagem

Fumaça e vapor são regiões aéreas simplificadas e não exigem simulação física de gases. Podem coexistir com uma superfície líquida no chão.

2.4 — Objetos interativos

A ideia é criar uma estrutura genérica para objetos que armazenam substâncias.

Objeto
	
Conteúdo
	
Capacidade
	
Comportamento

Barril de óleo
	
Óleo
	
80 unidades
	
Derrama ao quebrar

Barril de cerveja
	
Cerveja
	
80 unidades
	
Derrama ao quebrar

Barril de água
	
Água
	
80 unidades
	
Derrama ao quebrar

Garrafa
	
Líquido configurável
	
20 unidades
	
Quebra e libera conteúdo

Caneca
	
Bebida
	
10 unidades
	
Pode cair e derramar

Saco de alimento
	
Comida
	
30 unidades
	
Atrai animais se aberto

Tocha
	
Combustível
	
100 unidades
	
Fonte de calor e ignição

Fogueira
	
Combustível
	
200 unidades
	
Calor, luz e fumaça

Cerca de madeira
	
Material sólido
	
—
	
Pode incendiar

Caixa de madeira
	
Inventário
	
—
	
Pode quebrar ou queimar

Fonte de Eldoria
	
Água renovável
	
—
	
Beber e limpar

Sino metálico
	
—
	
—
	
Produz som quando atingido

Com isso, qualquer novo recipiente poderá participar do sistema simplesmente informando seu conteúdo, material e capacidade.

2.5 — Novas regras de interação

As regras abaixo são adicionadas às 31 do primeiro bloco. Quando uma regra anterior é refinada, ela mantém o mesmo identificador no código para não gerar conflitos.

ID
	
SE
	
+
	
ENTÃO

R32
	
Entidade
	
Superfície líquida
	
Transfere substância para pés ou patas

R33
	
Pés contaminados
	
Chão limpo
	
Produz rastro da substância

R34
	
Entidade com hábito de limpeza
	
Patas contaminadas
	
Lambe ou limpa as patas

R35
	
Limpeza por lambida
	
Substância nas patas
	
Transfere substância para ingestão

R36
	
Álcool ingerido
	
Dose suficiente
	
Aplica Embriagado

R37
	
Veneno ingerido
	
Dose suficiente
	
Aplica Envenenado

R38
	
Veneno residual
	
Água
	
Produz água contaminada

R39
	
Água contaminada
	
Água limpa suficiente
	
Reduz concentração até neutralizar

R40
	
Entidade suja
	
Água limpa
	
Remove sujeira gradualmente

R41
	
Pés oleosos
	
Material seco
	
Deixa rastro inflamável

R42
	
Rastro de óleo
	
Fogo
	
Propaga incêndio pelo rastro

R43
	
Entidade oleosa
	
Água
	
Reduz contaminação de óleo gradualmente

R44
	
Recipiente destruído
	
Conteúdo líquido
	
Derrama a substância

R45
	
Recipiente destruído
	
Conteúdo alimentar
	
Produz restos de alimento

R46
	
Madeira em chamas
	
Fim do combustível
	
Produz cinzas

R47
	
Madeira em chamas
	
Combustão contínua
	
Produz fumaça

R48
	
Entidade
	
Fumaça densa por 3 s
	
Aplica Sufocado

R49
	
Vento
	
Fumaça
	
Desloca e acelera dissipação

R50
	
Calor intenso
	
Água em superfície
	
Produz vapor

R51
	
Vapor
	
Ambiente frio
	
Acelera condensação em água

R52
	
Entidade
	
Cinzas
	
Aplica Coberto de fuligem

R53
	
Cinzas
	
Água
	
Produz água suja

R54
	
Ácido
	
Entidade vulnerável
	
Aplica Corroído

R55
	
Ácido
	
Água suficiente
	
Dilui e neutraliza

R56
	
Criatura ferida
	
Movimento
	
Pode deixar rastro de sangue

R57
	
Criatura com olfato
	
Rastro de sangue
	
Investiga o rastro

R58
	
Criatura faminta
	
Alimento detectado
	
Aumenta prioridade de alimentação

R59
	
Criatura
	
Consumo de alimento
	
Aplica Saciedade

R60
	
Criatura
	
Consumo de água
	
Remove Desidratado

R61
	
Criatura embriagada
	
Movimento
	
Aplica desvio de direção a cada 2 s

R62
	
Embriaguez intensa
	
Fim de atividade
	
Aplica Sonolento

R63
	
Criatura sonolenta
	
Local seguro
	
Pode adormecer

R64
	
Criatura adormecida
	
Dano ou ruído próximo
	
Acorda imediatamente

R65
	
Criatura vulnerável
	
Rugido, explosão ou fogo próximo
	
Aplica Assustado

R66
	
Criatura com agressividade elevada
	
HP abaixo de 25%
	
Pode ficar Enfurecida

R67
	
Alimento
	
Veneno
	
Contamina alimento

R68
	
Alimento contaminado
	
Consumo
	
Transfere veneno ingerido

R69
	
Alimento
	
Calor moderado
	
Converte alimento cru em cozido

R70
	
Alimento
	
Calor excessivo
	
Converte alimento em queimado

R71
	
Criatura
	
Consumo de alimento cozido adequado
	
Aplica Revigorado

R72
	
Criatura perfumada
	
Predador com olfato
	
Aumenta distância de detecção

R73
	
Superfície inflamável
	
Tocha derrubada e acesa
	
Inicia combustão

R74
	
Criatura
	
Contato direto com líquido contaminado
	
Adquire contaminação corporal

R75
	
Entidade com fogo corporal
	
Contato prolongado com combustível seco
	
Pode iniciar fogo ambiental

44 novas regras, totalizando 75 interações.

A R19 do primeiro bloco passa a utilizar concentração real de veneno quando o segundo bloco estiver ativo. Água suficiente neutraliza; água insuficiente apenas dilui.

Prevenção de interações infinitas

As regras devem trabalhar com eventos específicos:

Ação realizada.

Entrada ou permanência em superfície.

Estado aplicado ou removido.

Substância transferida.

Material destruído.

Limiar de exposição atingido.

Um gato não deve executar a ação de lamber a pata 60 vezes por segundo. A IA escolhe a ação, executa uma animação de aproximadamente 2 segundos e possui um intervalo mínimo de 15 segundos antes de tentar novamente.

2.6 — Animais e comportamentos

Recomendo introduzir quatro animais não hostis nesta etapa. Eles possuem pequenas rotinas e utilizam exatamente o mesmo sistema de estados dos monstros.

Animal
	
Local
	
Comportamentos

Gato
	
Casas e tavernas de Eldoria
	
Limpa patas, caça ratos, procura calor e dorme

Cachorro
	
Ruas e casas
	
Fareja rastros, bebe água, procura alimento e foge de ameaças

Rato
	
Tavernas e depósitos
	
Procura restos de comida, foge de gatos e se esconde

Galinha
	
Quintais e arredores
	
Procura alimento no chão, foge de predadores e de ruídos

Propriedades comportamentais

Propriedade
	
Gato
	
Cachorro
	
Rato
	
Galinha
	
Lobo

Olfato, tiles
	
4
	
10
	
5
	
2
	
12

Coragem, 0–100
	
35
	
55
	
10
	
15
	
75

Tendência de limpeza
	
90
	
35
	
50
	
20
	
30

Curiosidade
	
80
	
85
	
65
	
40
	
45

Sociabilidade
	
35
	
90
	
40
	
70
	
80

Agressividade
	
30
	
40
	
5
	
5
	
90

Esses atributos são dados configuráveis. Não devem existir funções exclusivas como fazer_gato_ficar_bebado().

Novas reações dos inimigos

Inimigo
	
Comportamento

Javali
	
Investiga alimentos e pode comer comida contaminada

Lobo
	
Segue rastros de sangue e procura presas vulneráveis

Aranha venenosa
	
Deixa rastros contaminados se estiver coberta de veneno

Sapo venenoso
	
Procura água e pode transportar veneno nas patas

Rei Javali
	
Pode destruir recipientes e cercas durante investidas

Novas reações dos NPCs

NPC
	
Reação

Taverneiro
	
Limpa bebidas derramadas quando não existe perigo

Guarda
	
Investiga ruídos fortes e incêndios

Mercador
	
Afasta-se de fumaça e substâncias perigosas

Curandeira
	
Pode priorizar entidades próximas envenenadas ou feridas

Frequentador de taverna
	
Bebe, conversa, descansa e pode ficar embriagado

Morador
	
Pode buscar água para ajudar a extinguir fogo

Essas ocupações alteram as prioridades de ações, mas não as leis elementais.

2.7 — Cinco histórias emergentes do segundo bloco

1. O gato bêbado da taverna

Um NPC derruba uma caneca de cerveja. Um gato atravessa a poça e adquire álcool nas patas. Depois de algum tempo, ele para para se limpar e ingere a bebida. Devido à baixa massa corporal, fica embriagado, anda irregularmente e procura um canto para dormir.

2. O incêndio que seguiu um cachorro

Um cachorro pisa em uma poça de óleo e deixa rastros ao caminhar pela rua. Uma faísca atinge um dos rastros inflamáveis. O fogo se propaga pelas células conectadas até alcançar o barril de onde o óleo vazou.

3. O caçador virou caça

Um javali ferido deixa sangue na floresta. O jogador abandona o combate. Um lobo detecta o rastro, segue o javali e inicia uma caçada independente da presença do jogador.

4. O jantar envenenado

Uma aranha libera veneno próximo a restos de alimento. A comida fica contaminada. Um javali faminto come os restos, fica envenenado e acaba vulnerável a outros predadores.

5. O desastre na taverna

Uma tocha derrubada incendeia um móvel. A combustão gera fumaça. Os clientes começam a tossir e abandonam o estabelecimento. Um morador busca água, enquanto o guarda investiga o local e o taverneiro aguarda condições seguras para retornar.

2.8 — Limites técnicos do segundo bloco

Recurso
	
Limite inicial por mapa

Regiões temporárias de superfície
	
48

Células dinâmicas totais
	
384

Células de fogo simultâneas
	
32

Células de fumaça e vapor
	
48

Rastros ativos
	
64

Animais decorativos com IA ativa
	
12

Substâncias simultâneas por entidade
	
4

Estados simultâneos por entidade
	
12

Busca por comida e água
	
A cada 3 s

Busca por rastros
	
A cada 2 s

Atualização ambiental
	
4 Hz

Atualização de necessidades
	
A cada 10 s

Novas propagações por tick
	
6

Os rastros devem compartilhar a estrutura de células ambientais, e não existir como centenas de novos nós independentes na árvore de cenas do Godot.

BLOCO 3 — FINAL

Ecossistema vivo, clima, economia, ciclo de dia e noite e espírito de luz

O terceiro bloco conecta todos os sistemas. O mundo começa a possuir consequências que sobrevivem ao acontecimento que as originou.

Uma tempestade pode afetar a floresta, reduzir a disponibilidade de recursos, alterar o estoque de um mercador e fazer com que NPCs procurem abrigo. Uma noite fria pode concentrar animais próximos a uma fogueira. Um incêndio pode interromper temporariamente o funcionamento de uma loja.

O jogador passa a habitar um mundo que possui funcionamento próprio.

3.1 — Novos estados das entidades

Estado
	
Duração
	
Efeito
	
Representação visual

Hipotermia
	
30 s, renovável
	
Velocidade −20%; regeneração de stamina −30%
	
Tremores e respiração visível

Superaquecido
	
20 s
	
Consumo de stamina +25%
	
Suor e distorção de calor

Exausto
	
20 s
	
Velocidade −15%; ataque −15%
	
Respiração pesada

Descansado
	
120 s
	
Regeneração de stamina +15%
	
Ícone no HUD

Desorientado
	
8 s
	
Precisão −20%; percepção −25%
	
Partículas espiraladas

Amedrontado pela escuridão
	
Enquanto exposto
	
Prioriza locais iluminados
	
Postura defensiva

Enraizado
	
3 s
	
Impede deslocamento, mas permite atacar
	
Raízes nos pés

Energizado
	
8 s
	
Velocidade de ataque +10%
	
Faíscas suaves

Purificado
	
15 s
	
Duração de novos envenenamentos −50%
	
Partículas brancas

Corrompido
	
30 s
	
Cura recebida −20%
	
Partículas roxas

Inspirado
	
20 s
	
Regeneração de stamina +10%
	
Brilho dourado

Abençoado pela luz
	
20 s
	
Dano de corrupção recebido −25%
	
Aura branca e dourada

Oculto
	
Enquanto condição válida
	
Detecção visual −40%
	
Sprite discretamente escurecido

Revelado
	
10 s
	
Remove Oculto e impede reaplicação
	
Contorno luminoso

Abrigado
	
Enquanto protegido
	
Impede exposição direta a chuva e neve
	
Sem partículas obrigatórias

Total acumulado: 40 estados.

Os bônus positivos devem ser moderados para que o ambiente seja relevante, mas não transforme cada combate em uma combinação obrigatória de dezenas de efeitos.

3.2 — Novas superfícies ambientais

Superfície
	
Tamanho
	
Duração
	
Origem
	
Desaparecimento

Neve acumulada
	
Por tile
	
Enquanto houver condições
	
Nevasca
	
Derretimento

Neve compactada
	
1×1
	
120 s
	
Passagem repetida
	
Nova neve ou derretimento

Gelo fino
	
Até 4×4
	
60 s, renovável
	
Frio sobre água rasa
	
Calor ou quebra

Geada
	
Por tile
	
90 s, renovável
	
Madrugada fria
	
Sol ou calor

Solo ressecado
	
Até 4×4
	
Até umedecer
	
Calor e ausência de chuva
	
Água

Solo fértil
	
Até 4×4
	
180 s
	
Terra, água e matéria orgânica
	
Consumo de nutrientes

Vegetação regenerada
	
Por tile
	
Permanente
	
Crescimento
	
Corte ou incêndio

Esporos
	
2×2
	
15 s
	
Fungos e matéria em decomposição
	
Vento ou chuva

Matéria orgânica
	
1×1
	
180 s
	
Restos em decomposição
	
Absorção pelo solo

Corrupção
	
Até 3×3
	
90 s
	
Fonte de energia sombria
	
Purificação ou expiração

Solo purificado
	
Até 3×3
	
45 s
	
Espírito ou magia de luz
	
Expiração

Orvalho
	
Por tile
	
30 s
	
Madrugada úmida
	
Sol ou calor

Os estados amplos do terreno, como neve, umidade e ressecamento, não precisam criar uma poça em cada tile. Podem ser armazenados em regiões de 8×8 tiles, com alterações individuais somente onde houver interação.

3.3 — Propriedades ambientais do mundo

Cada região do mapa passa a ter um pequeno conjunto de variáveis ambientais.

Variável
	
Escala
	
Influencia

Temperatura
	
−20 a 50 °C
	
Congelamento, secagem e calor corporal

Umidade
	
0–100
	
Chuva, fogo e vegetação

Luminosidade
	
0–100
	
Visibilidade, medo e atividade

Intensidade do vento
	
0–3
	
Fogo, fumaça e secagem

Direção do vento
	
8 direções
	
Propagação ambiental

Fertilidade
	
0–100
	
Regeneração vegetal

Corrupção
	
0–100
	
Energia sombria

Ruído
	
0–100
	
Detecção e comportamento

Abrigo
	
Verdadeiro/falso
	
Proteção contra precipitação

Esses valores são variáveis de gameplay. Não precisam reproduzir perfeitamente o comportamento físico do mundo real.

Temperatura corporal e exposição

Condição ambiental
	
Tempo de exposição
	
Resultado

Temperatura abaixo de 5 °C
	
10 s
	
Resfriado

Temperatura abaixo de 0 °C
	
20 s
	
Hipotermia

Frio intenso e corpo molhado
	
10 s
	
Hipotermia

Temperatura acima de 35 °C
	
20 s
	
Superaquecido

Próximo de fogueira
	
5 s
	
Aquecido

Abrigo e fonte de calor
	
10 s
	
Remove Hipotermia

Descanso em local adequado
	
15 s
	
Descansado

3.4 — Integração com o clima existente

Clima
	
Efeito sistêmico

Limpo
	
Acelera secagem, melhora visibilidade e favorece regeneração vegetal

Nublado
	
Reduz luminosidade e velocidade de evaporação

Chuva
	
Molha entidades, cria poças, forma lama e extingue fogo

Tempestade
	
Intensifica chuva, gera vento e descargas elétricas

Neve
	
Reduz temperatura, acumula neve e favorece congelamento de água rasa

Neblina
	
Reduz alcance visual em 35%, sem reduzir olfato ou audição

Vento forte
	
Desloca fumaça, acelera secagem e direciona incêndios

Madrugada fria
	
Pode gerar geada e orvalho

Modificadores de propagação do fogo

Condição
	
Intervalo de propagação

Normal
	
2 s

Tempo seco
	
1,5 s

Solo extremamente seco
	
1 s

Vento forte, a favor
	
1 s

Vento forte, contra
	
4 s

Umidade elevada
	
4 s

Material molhado
	
Não propaga

Chuva direta
	
Extinção em 3 s

O intervalo final nunca deve ser inferior a 1 segundo. Mesmo durante uma tempestade de eventos, o fogo permanece limitado pelo orçamento de células do mapa.

3.5 — Integração com dia e noite

Período
	
Mudança ambiental
	
Comportamento

Amanhecer
	
Aumento gradual de luz
	
Moradores acordam; lojas abrem

Manhã
	
Temperatura sobe
	
Animais procuram comida

Meio-dia
	
Maior luminosidade e calor
	
Criaturas sensíveis ao calor procuram sombra

Entardecer
	
Temperatura começa a cair
	
Mercadores encerram atividades

Noite
	
Luminosidade reduzida
	
Guardas patrulham; animais noturnos saem

Madrugada
	
Temperatura mínima
	
Animais procuram abrigo e calor

Alcance de percepção

Condição
	
Detecção visual

Luz normal
	
100%

Neblina
	
65%

Escuridão
	
50%

Escuridão e neblina
	
35%

Entidade Oculta
	
−40% adicional

Entidade iluminada
	
100% do alcance normal, antes dos outros modificadores

A percepção final não deve ser inferior a 25% do alcance visual base. Olfato e audição continuam sendo canais independentes.

Isso cria diferenças naturais entre classes: o Arqueiro depende mais da visibilidade, enquanto uma Maga de Fogo pode iluminar o ambiente com suas habilidades e o Guerreiro pode utilizar a lanterna para explorar.

3.6 — Sistema de economia ambiental

Não recomendo começar com uma economia totalmente simulada, na qual cada NPC possui salário, gastos, patrimônio e orçamento individual.

Para Paradise RPG, basta uma economia baseada em estoque, produção, consumo, abastecimento e condições ambientais.

Recursos econômicos

Recurso
	
Origem
	
Consumidores

Madeira
	
Floresta e lenhadores
	
Ferreiros, construções e fogueiras

Carne
	
Animais e caçadores
	
Tavernas e cozinheiros

Ervas
	
Vegetação
	
Curandeiras e alquimistas

Minérios
	
Minas e mercadores
	
Ferreiros

Água
	
Fontes e recipientes
	
Moradores e tavernas

Alimentos
	
Fazendas e fornecedores
	
Moradores e animais

Óleo
	
Fornecedores
	
Lanternas e tochas

Couro
	
Caçadores
	
Artesãos

Bebidas
	
Tavernas e fornecedores
	
Frequentadores

Estoques iniciais sugeridos

Estabelecimento
	
Produto
	
Estoque-alvo
	
Reposição por dia de jogo

Taverna
	
Alimento
	
30
	
15

Taverna
	
Cerveja
	
40
	
20

Ferreiro
	
Madeira
	
30
	
15

Ferreiro
	
Minério
	
50
	
20

Mercador
	
Óleo
	
20
	
10

Curandeira
	
Ervas
	
40
	
15

Mercador
	
Couro
	
25
	
10

O preço depende da proporção entre estoque disponível e estoque-alvo.

Simulador de economia de Eldoria
Teste como a escassez modifica o preço de um produto.
Preço normal em ouro
Estoque-alvo: 40
Estoque disponível

20 unidades

Preço atualizado
125 G
Variação de preço
+25%
Estoque reduzido.

O preço pode variar de −20% a +50%, evitando inflação infinita.

Consequências ambientais na economia

Acontecimento
	
Consequência econômica

Incêndio na floresta
	
Produção local de madeira −30% no próximo ciclo

Tempestade forte
	
Abastecimento −20%

Nevasca
	
Produção de ervas −25%

Destruição de barril
	
Perda da quantidade real armazenada

Chuva moderada
	
Regeneração de ervas +15%

Excesso de predadores
	
Menor produção de caça, se houver redução das presas

Solo fértil
	
Produção vegetal +25%

Água contaminada
	
Fonte deixa de ser considerada segura

Loja com fogo ativo
	
Funcionamento temporariamente interrompido

Jogador vende recursos
	
Estoque correspondente aumenta

Os preços devem ser recalculados somente a cada 5 minutos reais ou na mudança de dia do jogo. Não precisam mudar a cada item vendido.

Proteção contra exploração econômica

Para o futuro MMO:

Recursos só entram no estoque mediante produção real, reposição programada ou venda.

Incêndios provocados por jogadores não geram recompensas diretas.

O preço de compra pelo lojista será, inicialmente, 40% do preço normal de venda ajustado.

O estoque possui capacidade máxima de duas vezes o estoque-alvo.

Eventos ambientais possuem penalidade econômica máxima de 50% por ciclo.

A cidade sempre recebe uma reposição mínima dos produtos essenciais.

Isso impede que jogadores destruam todos os recursos de Eldoria para manipular indefinidamente os preços.

3.7 — Espírito de luz

O espírito de luz já existente pode deixar de ser apenas um guia visual e passar a representar um elemento próprio do mundo: Luz Espiritual.

Ele não deve resolver automaticamente todos os problemas do jogador. Seu papel é perceber, revelar, orientar e purificar pequenas ameaças.

Propriedades do espírito

Atributo
	
Valor inicial

Raio de iluminação
	
4 tiles

Alcance de detecção de corrupção
	
8 tiles

Energia espiritual
	
100

Regeneração durante o dia
	
2 pontos/s

Regeneração durante a noite
	
0,5 ponto/s

Custo de purificação
	
15 pontos por célula

Custo de revelação
	
5 pontos

Intervalo entre ações especiais
	
10 s

Raio de purificação
	
1 tile

Comportamentos sistêmicos do espírito

Situação
	
Reação

Jogador entra na escuridão
	
Aproxima-se e ilumina o caminho

Corrupção nas proximidades
	
Brilha mais intensamente e olha na direção da fonte

Criatura oculta próxima
	
Pode revelá-la mediante gasto de energia

Jogador entra em área envenenada
	
Emite sinal visual de alerta

Jogador fica desorientado
	
Aproxima-se e orienta para o caminho anterior seguro

Ambiente purificado
	
Reduz intensidade do brilho

Energia muito baixa
	
Diminui raio de luz e suspende ações especiais

Jogador está próximo de fonte espiritual segura
	
Pode regenerar energia mais rapidamente

O espírito não apaga incêndios, não produz água e não cura automaticamente todo tipo de dano.

Elementos espirituais

Elemento
	
Natureza

Luz
	
Revelação, iluminação e orientação

Luz espiritual
	
Purificação e proteção limitada

Corrupção
	
Contaminação espiritual e redução de cura

Energia espiritual
	
Recurso utilizado nas interações especiais

A corrupção poderá posteriormente ser utilizada nas Ruínas Arcanas, no Pântano das Almas Perdidas e em outras expansões do Paradise RPG, aproveitando o mesmo sistema criado em Eldoria e na Floresta.

3.8 — Novas regras de interação

ID
	
SE
	
+
	
ENTÃO

R76
	
Água rasa
	
Temperatura abaixo de 0 °C por 20 s
	
Forma gelo fino

R77
	
Gelo fino
	
Peso acima da resistência
	
Quebra e retorna a água

R78
	
Entidade
	
Quebra de gelo sob os pés
	
Aplica Molhado e Resfriado

R79
	
Neve
	
Movimento repetido
	
Compacta a neve

R80
	
Neve compactada
	
Movimento
	
Velocidade −15%

R81
	
Neve
	
Fonte de calor
	
Derrete e produz água

R82
	
Neve derretida
	
Terra
	
Forma lama

R83
	
Frio prolongado
	
Entidade desprotegida
	
Aplica Hipotermia

R84
	
Frio
	
Entidade molhada
	
Reduz pela metade o tempo até Hipotermia

R85
	
Hipotermia
	
Abrigo aquecido
	
Remove Hipotermia após exposição

R86
	
Calor intenso
	
Entidade exposta
	
Aplica Superaquecido

R87
	
Entidade superaquecida
	
Água ou sombra fresca
	
Acelera recuperação

R88
	
Entidade
	
Stamina abaixo de 10%
	
Aplica Exausto

R89
	
Entidade descansando
	
Local seguro
	
Aplica Descansado

R90
	
Chuva
	
Solo ressecado
	
Aumenta umidade

R91
	
Calor prolongado
	
Solo úmido
	
Reduz umidade

R92
	
Solo seco
	
Vegetação
	
Aumenta inflamabilidade

R93
	
Vento forte
	
Incêndio
	
Reduz intervalo de propagação a favor do vento

R94
	
Chuva
	
Cinzas
	
Produz água suja e pode enriquecer o solo

R95
	
Matéria orgânica
	
Solo úmido
	
Aumenta fertilidade

R96
	
Solo fértil
	
Tempo e umidade adequados
	
Regenera vegetação

R97
	
Alimento abandonado
	
Tempo de decomposição
	
Produz matéria orgânica

R98
	
Matéria orgânica
	
Umidade elevada
	
Pode produzir esporos

R99
	
Criatura sensível
	
Esporos inalados
	
Aplica Desorientado

R100
	
Vento
	
Esporos
	
Desloca ou dispersa a região

R101
	
Chuva
	
Sangue e rastros expostos
	
Reduz duração

R102
	
Neblina
	
Percepção visual
	
Alcance ×0,65

R103
	
Escuridão
	
Entidade com baixa coragem
	
Ativa medo da escuridão

R104
	
Entidade com medo
	
Fonte de luz segura
	
Remove medo da escuridão

R105
	
Entidade furtiva
	
Escuridão
	
Aplica Oculto

R106
	
Entidade oculta
	
Luz intensa
	
Remove Oculto

R107
	
Entidade oculta
	
Luz espiritual
	
Aplica Revelado

R108
	
Criatura vulnerável à corrupção
	
Solo corrompido
	
Aplica Corrompido

R109
	
Corrupção
	
Luz espiritual
	
Reduz intensidade de corrupção

R110
	
Solo corrompido
	
Corrupção reduzida a zero pela luz
	
Converte em solo purificado

R111
	
Entidade
	
Solo purificado
	
Aplica Purificado

R112
	
Entidade purificada
	
Veneno
	
Reduz duração pela metade

R113
	
Espírito de luz
	
Entidade corrompida
	
Pode remover corrupção mediante energia

R114
	
Espírito de luz
	
Jogador desorientado
	
Orienta para área segura

R115
	
Espírito de luz
	
Fonte espiritual
	
Recupera energia

R116
	
Entidade próxima de espírito ativo
	
Ambiente de medo
	
Pode receber Inspirado

R117
	
Magia de luz espiritual
	
Entidade receptiva
	
Aplica Abençoado pela luz

R118
	
Raízes mágicas
	
Entidade atingida
	
Aplica Enraizado

R119
	
Raízes
	
Fogo
	
Destrói raízes e remove Enraizado

R120
	
Entidade condutora e resistente a eletricidade
	
Raio
	
Pode receber Energizado

R121
	
Fonte de água contaminada
	
NPC com sede
	
NPC procura outra fonte, se detectar contaminação

R122
	
Vegetação destruída
	
Produção de recursos
	
Reduz rendimento no próximo ciclo

R123
	
Solo fértil
	
Produção vegetal
	
Aumenta rendimento

R124
	
Estoque de loja
	
Redução abaixo do alvo
	
Aumenta preço dentro dos limites

R125
	
Estoque de loja
	
Excedente
	
Reduz preço dentro dos limites

R126
	
Tempestade
	
Abastecimento externo
	
Reduz reposição do ciclo

R127
	
Estabelecimento
	
Fogo ou fumaça perigosa
	
Suspende atendimento

R128
	
Estabelecimento inseguro
	
Perigo removido
	
Inicia limpeza e recuperação

R129
	
Estabelecimento recuperado
	
Horário de funcionamento
	
Retoma atendimento

R130
	
NPC ao ar livre
	
Chuva ou nevasca forte
	
Aumenta prioridade de procurar abrigo

R131
	
Animal com frio
	
Fogueira segura
	
Aumenta prioridade de aproximação

R132
	
Predador noturno
	
Anoitecer
	
Aumenta prioridade de caça

R133
	
Animal diurno
	
Anoitecer
	
Aumenta prioridade de descanso

R134
	
Entidade abrigada
	
Chuva ou neve
	
Bloqueia exposição direta

R135
	
Recipiente com água exposto
	
Temperatura abaixo de 0 °C
	
Congela conteúdo

R136
	
Recipiente com gelo
	
Calor
	
Descongela conteúdo

R137
	
Solo suficientemente úmido
	
Madrugada fria
	
Pode produzir orvalho ou geada

R138
	
Geada ou orvalho
	
Sol ou calor
	
Derrete ou evapora

63 novas regras, totalizando 138 interações sistêmicas nos três blocos.

3.9 — Ecossistema e inteligência artificial final

Cada criatura poderá possuir um conjunto de necessidades e tendências comportamentais.

Necessidade
	
Intervalo de atualização
	
Ações relacionadas

Fome
	
10 s
	
Procurar e consumir alimentos

Sede
	
10 s
	
Procurar e beber água

Segurança
	
1 s
	
Fugir, esconder-se ou buscar proteção

Temperatura
	
5 s
	
Procurar sombra, calor ou abrigo

Descanso
	
10 s
	
Dormir ou repousar

Higiene
	
10 s
	
Limpar corpo ou patas

Curiosidade
	
5 s
	
Investigar ruídos e objetos

Socialização
	
15 s
	
Aproximar-se de aliados

Ocupação
	
10 s
	
Trabalhar, patrulhar ou atender

Territorialidade
	
5 s
	
Defender ou retornar ao território

Comportamentos finais

Entidade
	
Comportamento emergente

Gato
	
Caça ratos, dorme próximo a fontes de calor e evita tempestades

Cachorro
	
Segue rastros, procura pessoas conhecidas e pode alertar sobre ameaças

Rato
	
Procura alimento em depósitos e tavernas durante a noite

Galinha
	
Procura alimento durante o dia e abrigo à noite

Lobo
	
Segue rastros, caça animais vulneráveis e evita riscos ambientais

Javali
	
Procura comida, água e áreas vegetadas

Aranha
	
Favorece ambientes escuros e protegidos

Sapo
	
Procura umidade, água e áreas adequadas

Rei Javali
	
Defende território, reage a ferimentos e altera o ambiente com investidas

Guarda
	
Patrulha, investiga ameaças e orienta NPCs para áreas seguras

Mercador
	
Abre e fecha a loja, controla estoque e interrompe vendas em emergências

Taverneiro
	
Serve bebidas, utiliza alimentos, limpa e recupera o estabelecimento

Curandeira
	
Utiliza recursos medicinais para ajudar entidades próximas

Espírito de luz
	
Percebe corrupção, ilumina, orienta e purifica

Sistema de decisão por utilidade

Em vez de uma grande árvore de decisões específica para cada criatura, recomendo que as ações recebam pontuações de utilidade.

A criatura avalia as ações disponíveis e escolhe aquela com a maior pontuação, desde que possa executá-la.

Simulador de comportamento de uma criatura
Altere as condições ambientais para observar como a IA troca de prioridade sem utilizar uma história roteirizada.
Fome

70/100

Sede

40/100

Perigo ambiental

85/100

Frio

30/100

Cansaço

25/100

Criatura está em chamas
Existe água segura e acessível
Ação escolhida
Fugir do perigo

Fugir do perigo

119 pts

Procurar alimento

63 pts

Beber água

40 pts

Procurar calor

29 pts

Descansar

20 pts

Explorar

20 pts

Apagar as chamas

0 pts
Restaurar condições iniciais

O simulador é uma demonstração simplificada da lógica. Na implementação real, ações inacessíveis são descartadas, e a IA deve considerar distância, caminho seguro e custo da ação.

3.10 — Cinco histórias emergentes do bloco final
História 1 — A noite do grande incêndio

Durante um período de calor, a vegetação da floresta fica ressecada. Uma tempestade começa, e um raio incendeia uma árvore antes que a chuva seja suficiente para apagar as chamas.

O vento espalha o fogo, lobos e javalis fogem para regiões seguras, e parte da vegetação é destruída.

No dia seguinte, o rendimento de madeira diminui. O ferreiro possui menos combustível, o estoque baixa e os preços dos recursos afetados aumentam.

Posteriormente, as cinzas, a umidade e a fertilidade favorecem a regeneração vegetal.

História 2 — O inverno dos gatos de Eldoria

A neve começa a se acumular durante a madrugada. Gatos e cachorros expostos ficam resfriados e procuram fontes de calor.

Uma fogueira próxima à taverna atrai os animais. O taverneiro derruba alguns restos de comida, que atraem ratos.

Os gatos percebem os ratos e passam a caçá-los. A concentração de animais muda naturalmente conforme a temperatura, a alimentação disponível e o horário.

História 3 — A caçada sobre o lago congelado

Um lobo segue o rastro de sangue de um javali durante uma noite muito fria.

O javali atravessa uma região de gelo fino. Seu peso excede a resistência da superfície, que quebra.

O javali fica molhado e resfriado, e posteriormente entra em hipotermia. O lobo encontra uma presa enfraquecida, mas precisa decidir se atravessa a região perigosa ou espera que ela saia.

Nenhuma dessas etapas exige uma missão ou evento previamente escrito.

História 4 — A fonte contaminada

Um animal venenoso deixa resíduos nas proximidades de uma fonte acessível aos NPCs.

Parte do veneno entra em contato com a água. Um cachorro bebe antes que a contaminação seja detectada e fica envenenado.

Moradores que identificam o perigo procuram outra fonte. A curandeira pode utilizar ervas para ajudar o animal, reduzindo seu estoque de medicamentos.

Quando começa a chover, a entrada de água limpa dilui a contaminação até que a fonte volte a ser segura.

História 5 — A luz na floresta corrompida

Durante a noite, uma fonte de corrupção espalha energia sombria pelo terreno. Animais sensíveis evitam a região, enquanto criaturas resistentes continuam circulando.

O jogador entra na floresta e o espírito de luz percebe a corrupção. Seu brilho se intensifica e ele revela uma criatura escondida na escuridão.

Parte do solo é purificada, criando uma pequena região segura. O espírito consome energia, reduzindo sua capacidade de ajudar novamente.

O jogador precisa escolher entre continuar a exploração ou retornar a uma região iluminada e segura para recuperar recursos.

4. Arquitetura técnica geral para Godot 4

Esta arquitetura deve ser criada desde o primeiro bloco, mesmo que inicialmente apenas uma parte das funcionalidades esteja implementada.

A proposta é integrar o sistema aos efeitos, cenas e sistemas existentes, sem recriar o projeto.

4.1 — Módulos sugeridos

Os nomes abaixo são propostas de novos módulos. Não pressupõem que arquivos com esses nomes já existam no repositório.

Módulo
	
Responsabilidade

ChemistryEngine
	
Processar regras de interação

StatusComponent
	
Controlar estados de entidades

SurfaceManager
	
Gerenciar superfícies dinâmicas

MaterialRegistry
	
Registrar propriedades de materiais

ReactionRegistry
	
Armazenar regras elementais

ExposureComponent
	
Controlar exposição e transferência

EnvironmentManager
	
Integrar clima, temperatura e luminosidade

UtilityAI
	
Avaliar prioridades de comportamento

WorldSimulation
	
Coordenar ticks e limites

EconomyManager
	
Controlar estoques e preços

SpiritController
	
Integrar o espírito ao sistema ambiental

O StatusComponent deve atuar como adaptador dos estados existentes de queimadura, veneno, lentidão e atordoamento, preservando suas interfaces públicas sempre que possível.

4.2 — Estrutura dos dados

Recomendo que os dados sejam definidos em arquivos configuráveis, separados da lógica.

Texto simples
data/
  systemic/
    elements.json
    materials.json
    statuses.json
    surfaces.json
    reactions.json
    substances.json
    creature_traits.json
    behavior_actions.json
    climate_rules.json
    economy_rules.json
    simulation_limits.json

Isso permitirá criar novas combinações sem modificar diretamente o código principal.

Propriedades de uma entidade

Propriedade
	
Exemplo

Identificador
	
forest_wolf_001

Material
	
organic

Massa relativa
	
0.9

Condutividade
	
0.2

Inflamabilidade
	
0.3

Resistência ao fogo
	
0.0

Resistência ao veneno
	
0.1

Resistência ao gelo
	
0.1

Resistência elétrica
	
0.0

Estados ativos
	
wet, poisoned

Substâncias aderidas
	
water, blood

Propriedades comportamentais
	
predator, olfactory, nocturnal

Exemplo de configuração de reação
JSON
{
  "id": "R04",
  "trigger": "element_hit",
  "element": "lightning",
  "requires_status": "wet",
  "priority": 80,
  "effects": [
    {
      "type": "damage_multiplier",
      "value": 2.0
    },
    {
      "type": "apply_status",
      "status": "stunned",
      "duration_ticks": 6
    }
  ],
  "cooldown_ticks": 8,
  "once_per_event": true
}

Considerando 4 ticks por segundo, 6 ticks equivalem a 1,5 segundo.

A reação acima não conhece a classe, o nome ou a aparência da entidade atingida. Ela verifica somente o elemento e o estado.

Essa é a característica mais importante da arquitetura.

4.3 — Propriedades das células ambientais

Cada célula dinâmica pode armazenar:

Campo
	
Finalidade

Coordenada X/Y
	
Localização

Material base
	
Pedra, grama, madeira, terra

Líquido principal
	
Água, óleo, bebida etc.

Quantidade
	
Volume simplificado

Contaminante
	
Veneno, sangue etc.

Concentração
	
Intensidade do contaminante

Estado térmico
	
Normal, quente, congelado

Combustível restante
	
Controla duração de incêndio

Região aérea
	
Fumaça, vapor ou esporos

Tick de expiração
	
Determina desaparecimento

Identificador de origem
	
Impede reações recursivas

Para evitar complexidade desnecessária, uma célula não precisa armazenar infinitos líquidos simultaneamente.

A recomendação é utilizar um líquido principal, um contaminante, um estado térmico e uma região aérea por célula.

Camadas ambientais

Camada lógica
	
Exemplo

Terreno permanente
	
Pedra, grama, terra, água natural

Estado do terreno
	
Molhado, ressecado, congelado

Superfície temporária
	
Óleo, lama, cerveja, veneno

Energia
	
Fogo, eletricidade, corrupção

Região aérea
	
Fumaça, neblina, vapor

Entidade
	
Jogador, animal, NPC

Essa separação permite, por exemplo, que exista fumaça sobre uma poça de óleo em chamas sem precisar criar um tipo especial de superfície chamado “óleo em chamas com fumaça”.

4.4 — Ordem de processamento das regras

A ordem das interações deve ser fixa, evitando que a mesma situação produza resultados diferentes dependendo da ordem de execução de nós na cena.

Prioridade
	
Processamento

1
	
Receber eventos do mundo e das habilidades

2
	
Validar origem, posição e identificador

3
	
Verificar propriedades e imunidades

4
	
Resolver neutralizações e extinções

5
	
Resolver transformações de materiais

6
	
Aplicar modificadores de dano

7
	
Aplicar ou remover estados

8
	
Transferir substâncias

9
	
Calcular novas propagações

10
	
Atualizar necessidades e comportamento

11
	
Enfileirar alterações econômicas

12
	
Replicar alterações e atualizar efeitos visuais

As novas propagações devem ser executadas no tick seguinte. Isso evita que um único incêndio percorra toda a floresta em um único frame.

4.5 — Balanceamento de dano e estados

Os efeitos ambientais precisam ser úteis, especialmente para jogadores que aprendem a combinar elementos, mas não podem destruir o balanceamento do combate.

Parâmetro
	
Limite recomendado

Multiplicador elemental de dano direto
	
2×

Multiplicador de queimadura
	
1,5×

Dano sistêmico contínuo combinado
	
3% do HP máximo/s

Redução acumulada de velocidade
	
50%

Redução acumulada de defesa
	
25%

Bônus sistêmico de ataque
	
25%

Duração de imobilização individual
	
3 s

Resistência após imobilização
	
4 s

Bônus acumulado de regeneração
	
30%

Frequência de dano ambiental
	
1 vez/s por entidade

Resistência de chefes

Em vez de tornar o Rei Javali completamente imune às interações, ele recebe propriedades de resistência superiores.

Resistência
	
Criatura comum
	
Rei Javali

Dano percentual ambiental
	
0%
	
75%

Duração de controle
	
0%
	
60%

Deslocamento por vento
	
0%
	
80%

Intensidade de lentidão
	
0%
	
50%

Resistência ao medo
	
0%
	
70%

O jogador ainda poderá usar o ambiente contra chefes, mas não conseguirá derrotá-los simplesmente utilizando uma poça de veneno ou congelamento infinito.

4.6 — Combinações disponíveis para as classes

Classe
	
Combinação
	
Resultado

Guerreiro
	
Inimigo sobre gelo + investida
	
Dificulta recuperação de posição do inimigo

Guerreiro
	
Ataque contra recipiente
	
Libera conteúdo e altera o terreno

Guerreiro
	
Escudo ou equipamento metálico exposto
	
Participa de interações de condutividade, quando configurado

Maga de Fogo
	
Óleo + magia de fogo
	
Incêndio intensificado

Maga de Fogo
	
Grama seca + magia de fogo
	
Controle de área

Maga de Fogo
	
Gelo + fogo
	
Derretimento e remoção de congelamento

Arqueiro
	
Flecha com fogo + material inflamável
	
Ignição à distância

Arqueiro
	
Flecha + recipiente quebrável
	
Criação de superfície à distância

Arqueiro
	
Flecha envenenada + inimigo
	
Envenenamento

Habilidade de gelo
	
Água + gelo
	
Armadilha escorregadia

Habilidade elétrica
	
Água + raio
	
Controle de área condutor

Habilidade de vento
	
Fumaça + vento
	
Abre caminho temporariamente

Não é necessário distribuir todos os elementos igualmente entre as classes. Os elementos podem ser disponibilizados por habilidades existentes, itens consumíveis, equipamentos, monstros e pelo próprio ambiente.

5. Desempenho no PC e Android

O maior risco deste projeto não está na quantidade de regras, mas na quantidade de entidades e superfícies sendo verificadas simultaneamente.

138 regras registradas não significam 138 verificações por entidade a cada frame.

As regras devem ser indexadas pelo tipo de evento e pelas propriedades envolvidas.

5.1 — Limites de simulação acumulados

Recurso
	
Bloco 1
	
Bloco 2
	
Bloco 3

Regiões de poças
	
32
	
48
	
64

Células dinâmicas
	
256
	
384
	
512

Células de fogo
	
24
	
32
	
48

Células de uma cadeia de fogo
	
12
	
20
	
24

Células eletrificadas por descarga
	
6
	
8
	
12

Células de fumaça/vapor
	
0
	
48
	
64

Rastros
	
0
	
64
	
96

Estados por entidade
	
8
	
12
	
16

Animais decorativos ativos
	
0
	
12
	
20

NPCs com IA ambiental detalhada
	
16
	
24
	
32

Propagações por tick
	
4
	
6
	
8

Frequência ambiental
	
4 Hz
	
4 Hz
	
4 Hz

Eventos processados por tick
	
64
	
96
	
128

Eventos pendentes máximos
	
256
	
384
	
512

Esses limites são compartilhados pelo servidor ou simulador do mapa. Um celular mais rápido pode renderizar mais partículas, mas não deve receber regras de gameplay diferentes.

5.2 — Frequências de atualização

Sistema
	
Atualização

Movimento e combate
	
Frequência já existente

Interações ambientais
	
250 ms

Dano contínuo
	
1 s

Percepção de perigos
	
1 s

Busca por rastros
	
2 s

Busca por alimento
	
3 s

Temperatura corporal
	
5 s

Fome, sede e descanso
	
10 s

Regeneração ambiental
	
30 s

Economia
	
5 min ou mudança de dia

Rotina de NPCs distantes
	
10–30 s

5.3 — Técnicas obrigatórias de otimização

Técnica
	
Aplicação

Grade espacial
	
Buscar somente células e entidades próximas

Simulação por eventos
	
Não verificar todas as combinações continuamente

Object pooling
	
Reutilizar efeitos de fogo, fumaça, gotas e faíscas

TileMapLayer
	
Representar superfícies em tiles, sem um nó por poça

IA escalonada
	
Distribuir avaliações de criaturas entre ticks

Regiões inativas
	
Reduzir simulação detalhada longe dos jogadores

Junção de superfícies
	
Unificar poças adjacentes compatíveis

Filas limitadas
	
Impedir explosões de eventos simultâneos

Efeitos cosméticos locais
	
Não replicar cada partícula pela rede

Simulação por distância

Distância do jogador mais próximo
	
Nível de simulação

Até 16 tiles
	
Completa

De 17 a 32 tiles
	
Ambiental normal e IA reduzida

De 33 a 64 tiles
	
Atualizações simplificadas

Acima de 64 tiles
	
Eventos agregados e expiração por tick

Mapa sem jogadores
	
Rotinas agregadas, sem simulação detalhada de combate

No MMO, a distância deve considerar todos os jogadores presentes no mapa, e não apenas a posição de um cliente.

Orçamento de processamento

Como meta inicial, reservar aproximadamente:

Sistema
	
Orçamento médio por frame

Interações elementais
	
0,5 ms

Superfícies ambientais
	
0,5 ms

IA ambiental adicional
	
1,0 ms

Efeitos visuais adicionais
	
1,0 ms

Total desejado
	
3,0 ms

Esses valores são metas de engenharia, que precisam ser confirmadas com o profiler do Godot em aparelhos Android de entrada.

6. Preparação para o futuro MMO

Como Paradise RPG possui uma base de multiplayer e backend Node.js, o sistema deve ser pensado desde o início para uma simulação autoritativa no servidor.

O Godot será responsável por mostrar os efeitos, movimentar os personagens conforme o protocolo existente e apresentar respostas visuais. O servidor será responsável pelos resultados definitivos das interações sistêmicas.

6.1 — Determinismo

Problema
	
Solução

Durações divergentes
	
Utilizar ticks inteiros

Propagação aleatória
	
Gerador pseudoaleatório com semente controlada

Ordem diferente de eventos
	
Ordenação fixa por tick, prioridade e identificador

Diferenças de cálculos
	
Inteiros ou ponto fixo para atributos sistêmicos

Identificadores duplicados
	
Identificador único de evento

Estados inconsistentes
	
Autoridade do servidor

Cliente manipulando dano
	
Validação e cálculo no servidor

Cliente criando poças falsas
	
Servidor valida habilidade, posição e recursos

Exemplo de duração em ticks

Duração real
	
Ticks ambientais

1 s
	
4

1,5 s
	
6

2 s
	
8

6 s
	
24

15 s
	
60

30 s
	
120

60 s
	
240

O código deve utilizar a mesma base de dados de regras no cliente e no servidor, sem manter duas listas manuais independentes que possam divergir.

6.2 — Replicação de eventos pela rede

Evento
	
Informação necessária

Estado aplicado
	
Entidade, estado, intensidade e tick final

Estado removido
	
Entidade e identificador do estado

Superfície criada
	
Coordenadas, tipo, quantidade e duração

Superfície modificada
	
Coordenadas e novas propriedades

Superfície removida
	
Coordenadas

Material destruído
	
Identificador do objeto

Dano ambiental
	
Entidade, origem e valor

Ação do espírito
	
Tipo, alvo e resultado

Estoque atualizado
	
Loja, produto e quantidade

O servidor pode agrupar múltiplas alterações em um pacote por tick ambiental. Não é necessário enviar uma mensagem independente para cada partícula, chama ou gota.

6.3 — Persistência

Informação
	
Salvar no banco?

Estoque econômico
	
Sim

Recursos produzidos
	
Sim

Objetos importantes danificados
	
Sim

Corrupção persistente de regiões
	
Sim

Estados temporários de combate
	
Conforme política de desconexão

Energia espiritual
	
Sim

Poças pequenas
	
Não

Partículas
	
Não

Rastros de sangue
	
Não

Fumaça temporária
	
Não

Incêndios comuns
	
Não, salvo eventos especiais

Rotina individual de cada animal
	
Não; reconstruir por estado agregado

O PostgreSQL não deve receber gravações a cada tick. Alterações transitórias ficam na memória do servidor, e dados persistentes são gravados em intervalos controlados.

7. Proteções contra falhas e abusos sistêmicos

Um sistema emergente precisa permitir surpresas, mas também impedir que uma combinação não prevista destrua o funcionamento do jogo.

Risco
	
Proteção

Fogo infinito
	
Combustível finito e limite de propagação

Água infinita
	
Transferências conservam quantidade

Raio ricocheteando infinitamente
	
Uma reação por entidade por descarga

Congelamento permanente
	
Resistência temporária após controle

NPC preso procurando água
	
Timeout e ação alternativa

Criatura alternando ações constantemente
	
Intervalo mínimo de decisão e margem de prioridade

Rastro gerando outro rastro infinito
	
Transferência reduz quantidade original

Chuva criando milhares de poças
	
Limite de células e geração por regiões

Jogador destruindo Eldoria
	
Estruturas essenciais resistentes e reparação

Mercadores permanentemente indisponíveis
	
Rotina de recuperação

Extinção de animais
	
Reposição controlada de população

Manipulação econômica
	
Limites de preço e reposição mínima

Duplicação de recursos
	
Eventos idempotentes

Corrupção infinita
	
Fonte, intensidade e alcance limitados

Sobrecarga do celular
	
Orçamentos fixos e redução de efeitos cosméticos

Proteção de NPCs essenciais

NPCs responsáveis por missões principais não precisam ser imunes ao ambiente.

Eles podem ficar feridos, fugir, fechar lojas ou procurar tratamento. Entretanto, devem possuir uma propriedade de recuperação garantida, evitando que a morte permanente de um personagem impeça a conclusão da história.

Da mesma forma, edifícios essenciais podem ficar temporariamente danificados, mas devem possuir materiais estruturais resistentes e regras de reparação.

São políticas de design aplicadas por propriedades genéricas de importância e recuperação, não exceções codificadas pelo nome de cada NPC.

8. Testes obrigatórios por bloco

Antes de avançar para o bloco seguinte, as interações fundamentais precisam estar funcionando e possuir testes de regressão.

Bloco 1 — Validação

Teste
	
Resultado esperado

Atacar entidade molhada com raio
	
Dano dobrado e atordoamento

Atacar entidade molhada com fogo
	
Dano reduzido, sem queimadura imediata

Aplicar gelo sobre água
	
Superfície congelada

Entrar no lago em chamas
	
Queimadura removida

Incendiar grama seca
	
Propagação controlada

Incendiar grama durante chuva
	
Fogo extingue

Aplicar gelo repetidamente
	
Imobilização não permanente

Eletrificar lago
	
Propagação limitada

Criar 100 poças
	
Limites respeitados

Executar mesma sequência duas vezes
	
Mesmo resultado sistêmico

Bloco 2 — Validação

Teste
	
Resultado esperado

Gato pisa em cerveja e lambe patas
	
Embriaguez pela dose ingerida

Cachorro pisa em óleo
	
Rastros finitos de óleo

Incendiar rastro de óleo
	
Propagação pelas células conectadas

Aranha contamina alimento
	
Consumidor pode ser envenenado

Quebrar barril
	
Liberação da quantidade armazenada

Lobo encontra rastro de sangue
	
Investiga a origem

Fumaça invade área com NPCs
	
NPCs abandonam local

NPC procura água inacessível
	
Escolhe ação alternativa

Entidade lava patas
	
Contaminação é reduzida

Transferir substância repetidamente
	
Não cria volume adicional

Bloco 3 — Validação

Teste
	
Resultado esperado

Neve entra em contato com calor
	
Derretimento e criação de água

Animal pesado atravessa gelo fino
	
Gelo pode quebrar

Noite e neblina simultâneas
	
Percepção reduzida

Espírito encontra corrupção
	
Purificação mediante gasto de energia

Espírito sem energia
	
Suspende ações especiais

Incêndio reduz recursos
	
Economia reflete redução no próximo ciclo

Jogador tenta manipular preços
	
Limites econômicos respeitados

Estabelecimento incendiado
	
Fecha e recupera funcionamento

Todos os jogadores saem do mapa
	
Simulação detalhada é suspensa

Cliente reconecta ao servidor
	
Recebe estados e superfícies autoritativos

Tempestade com mapa no limite
	
Não ultrapassa orçamento de eventos

Mesmos eventos em clientes diferentes
	
Mesmo resultado de gameplay

9. Ordem recomendada de implementação
Roadmap de desenvolvimento

Fundação técnica

Registro de elementos, materiais, estados e eventos. Integração dos estados já existentes.

Superfícies e reações

Água, fogo, gelo, óleo, veneno, lama e eletricidade.

Propagação e reação dos inimigos

Fogo limitado, fuga, procura de água e percepção de perigos.

BLOCO 1 CONCLUÍDO

Transferência de substâncias

Contaminação, ingestão, patas, corpo, rastros e recipientes.

Animais e necessidades

Gatos, cachorros, ratos, galinhas, fome, sede e descanso.

Objetos e NPCs interativos

Barris, bebidas, alimento, fumaça, limpeza e reações a emergências.

BLOCO 2 CONCLUÍDO

Clima e ciclo ambiental

Temperatura, neve, vento, fertilidade, luminosidade e regeneração.

Ecossistema e economia

Produção, estoque, preços, rotinas, abastecimento e recuperação.

Espírito de luz

Corrupção, purificação, revelação, proteção e orientação.

Validação multiplayer e desempenho

Determinismo, replicação, persistência e testes de carga.

BLOCO 3 CONCLUÍDO
Os marcadores indicam os pontos futuros de conclusão de cada bloco, não funcionalidades já implementadas.
10. Resultado final do sistema
Regras de interação
138
Reutilizáveis por todo o mundo
Estados de entidades
40
Comportamentais e elementais
Tipos ambientais
31
Superfícies e regiões temporárias
Histórias emergentes
15
Exemplos de combinações naturais
Expansão cumulativa do sistema

Início

31 regras · 10 estados

Intermediário

75 regras · 25 estados

Final

138 regras · 40 estados
11. Os dez mandamentos do sistema sistêmico de Paradise RPG

Estas regras de desenvolvimento devem acompanhar o projeto em todas as futuras expansões.

Toda interação deve depender de propriedades, não do nome de uma entidade.

Jogadores, NPCs, animais e monstros obedecem às mesmas leis ambientais.

Substâncias possuem quantidade finita e não se multiplicam por transferência.

Toda propagação possui limite, custo e condição de encerramento.

Efeitos visuais representam resultados da simulação, não determinam seus resultados.

O ambiente pode agir independentemente da presença e das ações do jogador.

Nenhuma interação pode comprometer permanentemente a progressão principal.

Novos elementos devem aproveitar a arquitetura existente.

A simulação utiliza eventos, ticks fixos e resultados determinísticos.

O servidor terá a palavra final sobre qualquer interação que afete o gameplay.

Considerações finais de Game Design

Minha recomendação é não começar pela economia, pela fome dos NPCs ou pelos animais da cidade. O maior valor imediato está no Bloco 1, porque ele transforma as habilidades e os cenários que Paradise RPG já possui em ferramentas de combate estratégico.

Quando esse núcleo estiver funcionando, adicionar um barril de cerveja, um gato, uma tocha ou uma nova criatura deixará de ser apenas acrescentar conteúdo. Cada novo objeto aumentará naturalmente o número de situações possíveis.

Os valores numéricos apresentados são propostas iniciais de balanceamento. Não inspecionei nem alterei o código atual do repositório nesta etapa, portanto os nomes dos módulos, as interfaces, os limites de desempenho e a integração com os estados existentes precisam ser validados pelo programador. Também adotei decisões de design como recuperação de NPCs essenciais, economia com preços limitados e necessidades de sobrevivência inicialmente restritas às criaturas.

O objetivo final é que Paradise RPG alcance uma característica muito especial:

O jogador não precisa encontrar uma missão para viver uma história. Ele pode simplesmente caminhar pelo mundo e descobrir uma história acontecendo.

