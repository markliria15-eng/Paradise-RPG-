# Divisão dos chats do Paradise (decisão do dono, 2026-12-30)

- **"Episódios do Paradise"**: só vídeos dos episódios do jogo e aprendizado de técnicas de vídeo (o dono manda reels para estudar). Usa as skills `episodio-jogo-ia` e `roteiro-que-segura`. Não programa o jogo; pega o que já está pronto no repositório (branch `jogo-3d` ou `empresa`) para gravar.
- **"Atualização do RPG Paradise"**: toda a programação. Jogo **3D** com câmera alta e fixa (alvo: `docs/jogo3d/REFERENCIA_VALE_SELVAGEM.md`), modelos do Tripo (assinatura ativa desde 2026-12-30) e o que for feito junto com o ChatGPT. Trabalha na branch `jogo-3d` (commit e push autorizados nela; `main` só com pedido do dono).
- A "Empresa Paradise" (tarefa agendada 2x por dia) continua na branch `empresa` até o dono decidir se ela passa a trabalhar no 3D.

## Onde estão as coisas
- Herói 3D do Tripo: no computador do dono em `C:\Users\markl\Downloads\Paradise3D\heroi_tripo_knight.glb` (20 MB, GLB, textura 4K, esqueleto Mixamo de 65 ossos, **sem animações**). Não versionar no repositório público sem o dono pedir (é um modelo pago).
- No Tripo: "My Assets > Rigged > knight warrior 3d model" (projeto `5fd63ae8-6102-48f1-961a-17555f9963e4`); exportar não gasta crédito na assinatura.
- Teste offline no PC: `atualizacao_paradise.zip` na pasta do jogo + "Aplicar atualizacao Paradise.bat".
- Regras de cor: verde de folha escuro e calmo, nunca neon; nunca esmaecer a tela; mudança de cor global só com antes/depois aprovado.
