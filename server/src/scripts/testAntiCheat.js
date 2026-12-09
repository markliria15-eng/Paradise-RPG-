// Uso: node src/scripts/testAntiCheat.js (nao precisa de banco nem de npm install)
// Teste das regras anti-trapaca sem banco e sem dependencias (modulos externos trocados por dubles).
const Module = require("module");
const path = require("path");
const SRC = path.resolve(__dirname, "..");
const inv = new Map(); // "char:item" -> amount
const logs = [];
const kills = {};
let versaoConta = 0;
const feitas = new Set();
// zod falso: qualquer encadeamento (z.string().min(3).max(32)...) devolve ele mesmo
const zodFalso = new Proxy(function () {}, { get: () => zodFalso, apply: () => zodFalso });
const stubs = {
  dotenv: { config() {} },
  pg: { Pool: class { query() { return { rows: [] }; } } },
  ws: { Server: class { on() {} }, OPEN: 1 },
  jsonwebtoken: { verify: () => ({ sub: "1" }), sign: () => "t" },
  bcryptjs: {}, zod: { z: zodFalso },
  uuid: { v4: () => "id" },
};
const repoStub = {
  removeInventoryItem: async (c, it, n) => { const k = `${c}:${it}`; const v = inv.get(k) || 0; if (v < n) return false; inv.set(k, v - n); return true; },
  addInventoryItem: async (c, it, n) => { const k = `${c}:${it}`; inv.set(k, (inv.get(k) || 0) + n); },
  createListing: async (x) => x,
  appendTradeLog: async () => {},
  getCharacterGold: async () => ({ gold: 123 }),
  findById: async (id) => ({ id, username: "mark", banned: false, token_version: versaoConta, password_hash: "x" }),
  addKill: async (c, e) => { kills[e] = (kills[e] || 0) + 1; },
  getKills: async () => ({ ...kills }),
  isQuestDone: async (c, q) => feitas.has(q),
  markQuestDone: async (c, q) => { if (feitas.has(q)) return false; feitas.add(q); return true; },
};
const orig = Module._load;
Module._load = function (req, parent, isMain) {
  if (stubs[req]) return stubs[req];
  if (/repositories\//.test(req) || req.endsWith("/db/pool")) return new Proxy(repoStub, { get: (t, k) => t[k] || (async () => null) });
  if (req.endsWith("utils/logger")) return { warn: (...a) => logs.push(a.join(" ")), info() {}, error() {} };
  return orig.apply(this, arguments);
};
process.env.NODE_ENV = "test";
const WorldService = require(path.join(SRC, "services/worldService"));
const TradeManager = require(path.join(SRC, "managers/tradeManager"));
const MarketManager = require(path.join(SRC, "managers/marketManager"));
let falhas = 0;
function ok(cond, nome) { console.log((cond ? "  OK  " : "  FALHOU ") + nome); if (!cond) falhas++; }

(async () => {
  const w = new WorldService();
  const enviados = [];
  w.attachTransport({ send: (s, p) => enviados.push(p) });
  const sock = {};
  const p = w.playerManager.addSession(sock, { accountId: 1, character: { id: 7, name: "Mark", class: "Guerreiro", level: 10, xp: 100, hp: 500, mana: 100, gold: 1000, diamantes: 5, map: "city_eldoria", pos_x: 3600, pos_y: 3150 } });
  p.connectedAt = Date.now() - 3000;

  // salvamento
  await w.handleCharacterSave(sock, { state: { level: 60, xp: 999999999, gold: 999999999, diamonds: 999999, hp: 999999, mana: 50, map: "forest_boars", pos: { x: 10, y: 10 } } });
  ok(p.level === 10 && p.xp === 100, `salvamento nao sobe nivel nem xp, so o servidor paga (${p.level}, ${p.xp})`);
  ok(p.gold < 50000, `ouro 999.999.999 cortado (${p.gold})`);
  ok(p.diamonds === 5, `diamantes do cliente ignorados (${p.diamonds})`);
  ok(p.map === "city_eldoria" && p.pos.x === 3600, "salvamento nao teleporta nem troca de mapa");
  ok(p.hp <= 300 + 11 * 150, `vida dentro do maximo (${p.hp})`);
  await w.handleCharacterSave(sock, { state: { level: 11, gold: 10 } });
  ok(enviados.at(-1).ok === false, "salvamento repetido em menos de 2 s recusado");
  p.lastSaveAcceptedAt = Date.now() - 10000;
  await w.handleCharacterSave(sock, { state: { level: 11, gold: 10, xp: 50 } });
  ok(p.gold === 10, "gastar ouro e livre");
  p.lastSaveAcceptedAt = Date.now() - 3000;
  await w.handleCharacterSave(sock, { state: { level: 10, gold: 10, xp: 50 } });
  ok(p.xp === 100, `salvamento atrasado nao desfaz xp do servidor (${p.xp})`);

  // velocidade: pacotes de 60 px a cada 100 ms (600 px/s, o dobro do maximo)
  w.antiCheat.clear(99);
  let recusou = false;
  for (let i = 0; i < 20; i++) {
    const r = w.antiCheat.validateMove(99, { x: i * 60, y: 0 }, 1000 + i * 100);
    if (!r.ok) { recusou = true; break; }
  }
  ok(recusou, "andar no dobro da velocidade com muitos pacotes e recusado");
  w.antiCheat.clear(98);
  let andouNormal = true;
  for (let i = 0; i < 50; i++) {
    if (!w.antiCheat.validateMove(98, { x: i * 30, y: 0 }, 1000 + i * 100).ok) andouNormal = false;
  }
  ok(andouNormal, "andar na velocidade normal nunca e recusado");
  w.antiCheat.clear(97);
  w.antiCheat.validateMove(97, { x: 0, y: 0 }, 1000);
  ok(!w.antiCheat.validateMove(97, { x: 3000, y: 0 }, 31000).ok, "ficar parado 30 s e saltar 3000 px e recusado");

  // ouro: depois de comprar/criar, a memoria pega o ouro do banco (antes o salvamento desfazia a compra)
  await w.comOuroSincronizado(p, async () => ({ ok: true }));
  ok(p.gold === 123, `ouro da memoria igual ao do banco (${p.gold})`);
  p.gold = 10;

  // guilda e grupo
  let erroNome = false;
  try { await w.guildManager.createGuild(p, "  "); } catch (_) { erroNome = true; }
  ok(erroNome, "guilda sem nome recusada");
  w.partyManager.invite(7, 7);
  ok(!w.partyManager.accept(7), "convidar a si mesmo para o grupo nao vale");
  w.partyManager.invite(1, 2);
  w.partyManager.invites.get(2).at -= 3 * 60 * 1000;
  ok(!w.partyManager.accept(2), "convite de grupo vencido nao vale");
  for (const id of [11, 12, 13, 14, 15]) { w.partyManager.invite(10, id); w.partyManager.accept(id); }
  const grupo = [...w.partyManager.parties.values()].find((g) => g.leaderId === 10);
  ok(grupo.members.length === 5, `grupo para em 5 pessoas (${grupo.members.length})`);
  w.partyManager.invite(20, 11); w.partyManager.accept(11);
  ok(!grupo.members.includes(11), "entrar em outro grupo sai do anterior");

  // troca de mapa
  const nowMs = Date.now();
  p.pos = { x: 1000, y: 1000 };
  w.playerManager.queueMove(7, "forest_boars", { x: 960, y: 1040 });
  w.processMoves(nowMs);
  ok(p.map === "city_eldoria", "teleporte para a floresta sem portal recusado");
  p.pos = { x: 3830, y: 5560 };
  w.playerManager.queueMove(7, "forest_boars", { x: 960, y: 1040 });
  w.processMoves(nowMs + 200);
  ok(p.map === "forest_boars", "pelo portal da floresta entra");

  // abates pagos pelo servidor
  const xpAntes = p.xp;
  await w.handleEnemyKill(sock, { enemy: "Javali Selvagem", pos: { x: 1000, y: 1060 } });
  const recompensa = enviados.at(-1);
  ok(recompensa.type === "kill_reward" && p.xp === xpAntes + 20 && recompensa.gold >= 3 && recompensa.gold <= 8,
    `abate de javali paga 20 xp e 3-8 ouro (${recompensa.type}, xp ${p.xp - xpAntes}, ouro ${recompensa.gold})`);
  await w.handleEnemyKill(sock, { enemy: "General Infernal", pos: { x: 1000, y: 1060 } });
  ok(enviados.at(-1).type === "kill_rejected", `monstro que nao existe no mapa nao paga (${enviados.at(-1).reason})`);
  await w.handleEnemyKill(sock, { enemy: "Javali Selvagem", pos: { x: 6000, y: 4000 } });
  ok(enviados.at(-1).reason === "longe_demais", "abate longe do jogador nao paga");
  let pagos = 0;
  for (let i = 0; i < 200; i++) {
    await w.handleEnemyKill(sock, { enemy: "Javali Selvagem", pos: { x: 1000, y: 1060 } });
    if (enviados.at(-1).type === "kill_reward") pagos++;
  }
  ok(pagos < 40, `nao mata mais javalis do que a floresta tem (${pagos + 1} pagos de 201)`);
  ok(kills["Javali Selvagem"] === pagos + 1, "abates pagos ficam contados para as missoes");

  // missoes pagas pelo servidor
  p.ultimaMissaoEm = 0;
  await w.handleQuestComplete(sock, { questId: "jornada_15_o_ultimo_general" });
  ok(enviados.at(-1).type === "quest_rejected", `missao sem a anterior/fora do mapa nao paga (${enviados.at(-1).reason})`);
  await w.handleQuestComplete(sock, { questId: "furia_javalis" });
  const qr = enviados.at(-1);
  ok(qr.type === "quest_reward" || qr.reason === "faltam_abates" || qr.reason === "fora_do_mapa_da_missao", `missao da floresta: ${qr.type} ${qr.reason || ""}`);
  p.map = "city_eldoria"; p.ultimaMissaoEm = 0;
  await w.handleQuestComplete(sock, { questId: "jornada_1_primeiros_passos" });
  ok(enviados.at(-1).type === "quest_reward" && enviados.at(-1).xp === 80, `missao valida paga 80 xp (${enviados.at(-1).type})`);
  p.ultimaMissaoEm = 0;
  await w.handleQuestComplete(sock, { questId: "jornada_1_primeiros_passos" });
  ok(enviados.at(-1).reason === "missao_ja_paga", "a mesma missao nao paga duas vezes");
  p.ultimaMissaoEm = Date.now();
  await w.handleQuestComplete(sock, { questId: "paralela_1_ervas_de_eldoria" });
  ok(enviados.at(-1).reason === "missoes_rapidas_demais", "missoes em sequencia rapida demais esperam");
  p.map = "forest_boars"; p.pos = { x: 960, y: 1040 };
  p.pos = { x: 5000, y: 5000 };
  w.antiCheat.clear(7);
  w.playerManager.queueMove(7, "city_eldoria", { x: 3600, y: 3150 });
  p.level = 11; p.xp = 300;
  w.processMoves(nowMs + 400);
  ok(p.map === "city_eldoria", "renascer no spawn da cidade segura vale");
  ok(p.level === 10 && p.xp === 0, `renascer cobra a morte: 11 -> 10, xp zerado (${p.level}, ${p.xp})`);
  const { niveisPerdidosNaMorte } = require(path.join(SRC, "managers/antiCheatManager"));
  ok([4, 5, 24, 25, 50, 100].map(niveisPerdidosNaMorte).join() === "0,1,1,2,3,5", "quanto mais alto o nivel, mais niveis perde");

  // ataque
  const sock2 = {};
  const q = w.playerManager.addSession(sock2, { accountId: 2, character: { id: 8, name: "B", class: "Mago", level: 20, xp: 0, hp: 800, mana: 100, gold: 0, map: "forest_boars", pos_x: 100, pos_y: 100 } });
  p.map = "forest_boars"; p.level = 20; p.pos = { x: 5000, y: 5000 }; p.hp = 500;
  w.handlePvpAttack(sock, { targetCharacterId: 8, power: 1, baseAttack: 12 });
  ok(enviados.at(-1).reason === "out_of_range", "ataque do outro lado do mapa recusado");
  p.pos = { x: 150, y: 100 }; p.lastAttackAt = 0;
  q.hp = 99999; const hpAntes = q.hp;
  w.handlePvpAttack(sock, { targetCharacterId: 8, power: 9999, baseAttack: 99999 });
  ok(hpAntes - q.hp <= (30 + 20 * 15) * 4 + 4, `dano com forca/ataque absurdos limitado (${hpAntes - q.hp})`);
  w.handlePvpAttack(sock, { targetCharacterId: 8, power: 1, baseAttack: 12 });
  ok(enviados.at(-1).reason === "attack_too_fast", "ataque rapido demais recusado");

  // PvP: derrubado vira fantasma por 60 s, sem penalidade; anda, nao troca de mapa, revive onde morreu
  q.hp = 1; p.lastAttackAt = 0;
  const nivelQ = q.level;
  w.handlePvpAttack(sock, { targetCharacterId: 8, power: 1, baseAttack: 12 });
  ok(q.hp === 0 && q.fantasma && q.fantasma.tipo === "pvp", "derrubado no PvP vira fantasma");
  q.lastSaveAcceptedAt = Date.now() - 20000;
  w.pvpManager.combatTag.delete(8);
  await w.handleCharacterSave(sock2, { state: { level: 20, hp: 900 } });
  ok(q.hp === 0, `fantasma nao volta a vida pelo salvamento (${q.hp})`);
  w.playerManager.queueMove(8, "forest_boars", { x: 130, y: 100 });
  w.processMoves(Date.now());
  ok(q.pos.x === 130, "fantasma anda pelo mapa");
  w.playerManager.queueMove(8, "city_eldoria", { x: 2510, y: 2725 });
  w.processMoves(Date.now() + 100);
  ok(q.map === "forest_boars", "fantasma nao vai para a cidade nem passa portal");
  p.lastAttackAt = 0; const hpQ = q.hp;
  w.handlePvpAttack(sock, { targetCharacterId: 8, power: 1, baseAttack: 12 });
  ok(q.hp === hpQ, "fantasma nao apanha");
  w.handleGhostRevive(sock2);
  ok(enviados.at(-1).type === "ghost_rejected" && q.fantasma, "nao revive antes dos 60 s");
  q.fantasma.liberaEm = Date.now() - 1;
  w.handleGhostRevive(sock2);
  ok(!q.fantasma && q.hp >= 1 && q.pos.x === 100 && q.level === nivelQ, `revive onde morreu, sem penalidade (pos ${q.pos.x}, nivel ${q.level})`);

  // evento de chefe: fantasma so onde ha evento, no nivel dele e numa janela por intervalo
  q.map = "city_eldoria";
  w.handleGhostStart(sock2, { kind: "evento" });
  ok(enviados.at(-1).type === "ghost_rejected" && !q.fantasma, "fantasma de evento recusado onde nao ha evento");
  q.map = "forest_boars"; q.level = 30;
  w.handleGhostStart(sock2, { kind: "evento" });
  ok(q.fantasma && q.fantasma.tipo === "evento" && enviados.at(-1).waitMs >= 119000, "morrer no evento da floresta vira fantasma por 120 s");
  q.fantasma = null; q.hp = 100;
  const chaveEv = "8|forest_boars";
  w.killManager.janelasEvento.set(chaveEv, Date.now() - 20 * 60 * 1000);
  w.handleGhostStart(sock2, { kind: "evento" });
  ok(enviados.at(-1).type === "ghost_rejected", "fora da janela do evento a morte e normal (com penalidade)");
  q.hp = 100;

  // floresta: pontos em escala 4x (antes o portal de volta para Eldoria era recusado)
  const mm = w.mapManager;
  ok(mm.canChangeMap("forest_boars", { x: 810, y: 770 }, "city_eldoria", { x: 3600, y: 5450 }).via === "portal", "sair da floresta pelo portal vale");
  ok(mm.canChangeMap("forest_boars", { x: 7260, y: 4740 }, "bat_cave", { x: 760, y: 3300 }).via === "portal", "portal da floresta para a caverna vale");

  // habilidades: so crescem no ritmo de golpes possivel
  p.map = "forest_boars"; p.fantasma = null;
  p.skills = { fighting: { level: 20, xp: 0 }, distance: { level: 10, xp: 0 }, magic: { level: 10, xp: 0 }, protection: { level: 10, xp: 0 } };
  p.lastSaveAcceptedAt = Date.now() - 5000;
  await w.handleCharacterSave(sock, { state: { level: p.level, skills: { fighting: { level: 999, xp: 0 }, distance: { level: 10, xp: 0 }, magic: { level: 10, xp: 0 }, protection: { level: 10, xp: 0 } } } });
  ok(p.skills.fighting.level <= 21, `habilidade 20 -> pedido 999 fica no ritmo possivel (${p.skills.fighting.level})`);
  p.lastSaveAcceptedAt = Date.now() - 5000;
  await w.handleCharacterSave(sock, { state: { level: p.level, skills: { fighting: { level: 20, xp: 200 }, distance: { level: 10, xp: 0 }, magic: { level: 10, xp: 0 }, protection: { level: 10, xp: 0 } } } });
  ok(p.skills.fighting.level >= 20, `habilidade nao desce pelo salvamento (${p.skills.fighting.level})`);

  // chat de guilda sem guilda
  w.chatManager.recentMessages.clear();
  await w.handleChat(sock, { channel: "guild", text: "oi" });
  ok(enviados.at(-1).type === "chat_error", "canal de guilda sem guilda nao vira mensagem para todos");

  // troca
  const t = new TradeManager();
  const oferta = t.sanitizeOffer([{ itemId: "Item Que Nao Existe", amount: 5 }, { itemId: "Couro Rasgado", amount: -3 }, { itemId: "Couro Rasgado", amount: 2 }, { itemId: "Couro Rasgado", amount: 3 }]);
  ok(oferta.length === 1 && oferta[0].amount === 5, `oferta limpa: ${JSON.stringify(oferta)}`);
  const tr = t.openTrade({ characterId: 1 }, { characterId: 2 });
  ok(t.openTrade({ characterId: 1 }, { characterId: 3 }) === null, "ninguem em duas trocas");
  t.updateOffer(1, [{ itemId: "Couro Rasgado", amount: 5 }]);
  inv.set("2:Carne Crua", 3);
  t.updateOffer(2, [{ itemId: "Carne Crua", amount: 3 }]);
  const r1 = await t.finalize(tr);
  ok(!r1.ok && inv.get("2:Carne Crua") === 3, "troca com item que o jogador nao tem cancela e devolve tudo");
  inv.set("1:Couro Rasgado", 5);
  const tr2 = t.openTrade({ characterId: 1 }, { characterId: 2 });
  t.updateOffer(1, [{ itemId: "Couro Rasgado", amount: 5 }]);
  t.updateOffer(2, [{ itemId: "Carne Crua", amount: 3 }]);
  const r2 = await t.finalize(tr2);
  ok(r2.ok && inv.get("2:Couro Rasgado") === 5 && inv.get("1:Carne Crua") === 3 && inv.get("1:Couro Rasgado") === 0, "troca valida passa os itens no servidor");

  // mercado
  const m = new MarketManager();
  let erro = "";
  try { await m.createListing({ sellerCharacterId: 9, itemId: "Couro Rasgado", quantity: 1, price: 50 }); } catch (e) { erro = e.message; }
  ok(/nao tem/.test(erro), "anunciar item que nao tem no servidor recusado");
  erro = "";
  try { await m.createListing({ sellerCharacterId: 9, itemId: "Couro Rasgado", quantity: 1, price: 5e12 }); } catch (e) { erro = e.message; }
  ok(/invalid/.test(erro), "preco absurdo recusado");

  // pulseira de acesso: cancelada ao trocar a senha / sair de todos os aparelhos
  const authService = require(path.join(SRC, "services/authService"));
  let entrou = true;
  try { await authService.contaDoToken("t"); } catch (_) { entrou = false; }
  ok(entrou, "pulseira de acesso atual entra");
  versaoConta = 1;
  let barrou = false;
  try { await authService.contaDoToken("t"); } catch (e) { barrou = /encerrada/.test(e.message); }
  ok(barrou, "pulseira antiga (antes de trocar a senha) nao entra mais");
  versaoConta = 0;
  ok(require(path.join(SRC, "config")).jwtExpires === "1d", "pulseira vale 1 dia");

  ok(logs.some((l) => /ouro acima/.test(l)), "suspeitas vao para o log");
  console.log(falhas ? `${falhas} FALHA(S)` : "tudo certo");
  process.exit(falhas ? 1 : 0);
})();
