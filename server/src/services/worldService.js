const config = require("../config");
const AntiCheatManager = require("../managers/antiCheatManager");
const KillManager = require("../managers/killManager");
const QuestManager = require("../managers/questManager");
const MapManager = require("../managers/mapManager");
const PlayerManager = require("../managers/playerManager");
const EntityManager = require("../managers/entityManager");
const ChatManager = require("../managers/chatManager");
const TradeManager = require("../managers/tradeManager");
const GuildManager = require("../managers/guildManager");
const PvpManager = require("../managers/pvpManager");
const CombatManager = require("../managers/combatManager");
const BossManager = require("../managers/bossManager");
const EventManager = require("../managers/eventManager");
const PartyManager = require("../managers/partyManager");
const SaveManager = require("../managers/saveManager");
const ProfessionManager = require("../managers/professionManager");
const CraftingManager = require("../managers/craftingManager");
const PetManager = require("../managers/petManager");
const MountManager = require("../managers/mountManager");
const DungeonManager = require("../managers/dungeonManager");
const RankManager = require("../managers/rankManager");
const MarketManager = require("../managers/marketManager");
const VipManager = require("../managers/vipManager");
const AchievementManager = require("../managers/achievementManager");
const SeasonManager = require("../managers/seasonManager");
const mmoRepo = require("../repositories/mmoRepository");
const guildRepo = require("../repositories/guildRepository");
const logger = require("../utils/logger");

class WorldService {
  constructor() {
    this.mapManager = new MapManager();
    this.playerManager = new PlayerManager();
    this.entityManager = new EntityManager();
    this.chatManager = new ChatManager(config);
    this.tradeManager = new TradeManager();
    this.guildManager = new GuildManager();
    this.pvpManager = new PvpManager(this.mapManager);
    this.combatManager = new CombatManager({
      pvpManager: this.pvpManager,
      entityManager: this.entityManager
    });
    this.bossManager = new BossManager(this.entityManager);
    this.partyManager = new PartyManager();
    this.saveManager = new SaveManager();
    this.professionManager = new ProfessionManager();
    this.craftingManager = new CraftingManager({ professionManager: this.professionManager });
    this.petManager = new PetManager();
    this.mountManager = new MountManager();
    this.dungeonManager = new DungeonManager();
    this.rankManager = new RankManager();
    this.marketManager = new MarketManager();
    this.vipManager = new VipManager();
    this.achievementManager = new AchievementManager();
    this.seasonManager = new SeasonManager();
    this.eventManager = new EventManager({
      onBroadcast: (payload) => this.broadcastAll(payload),
      bossManager: this.bossManager
    });
    this.antiCheat = new AntiCheatManager();
    this.killManager = new KillManager();
    this.questManager = new QuestManager();
    this.lastSaveTick = Date.now();
  }

  async bootstrapMmoSystems() {
    await this.petManager.bootstrapDefinitions();
    await this.mountManager.bootstrapDefinitions();
    await this.dungeonManager.bootstrapDefinitions();
    await this.achievementManager.bootstrapDefinitions();
    await this.seasonManager.bootstrapDefinitions();
    await this.rankManager.computeAll();
  }

  attachTransport(transport) {
    this.transport = transport;
  }

  status() {
    const mapCounts = {};
    for (const player of this.playerManager.all()) {
      mapCounts[player.map] = (mapCounts[player.map] || 0) + 1;
    }
    return {
      onlinePlayers: this.playerManager.all().length,
      maps: mapCounts,
      tickMs: config.worldTickMs,
      saveIntervalMs: config.saveIntervalMs
    };
  }

  addPlayer(socket, payload) {
    const exists = this.playerManager.get(payload.character.id);
    if (exists) {
      throw new Error("Login duplicado com mesmo personagem.");
    }
    const session = this.playerManager.addSession(socket, payload);
    // guilda vinha sempre vazia depois de relogar (chat e convites de guilda paravam)
    guildRepo.guildOfCharacter(session.characterId)
      .then((g) => { if (g) session.guildId = g.id; })
      .catch(() => {});
    this.transport.send(socket, {
      type: "world_entered",
      self: session,
      map: this.mapManager.get(session.map)
    });
    this.sendMapSnapshot(session);
    this.broadcastMapExcept(session.map, session.characterId, {
      type: "player_joined",
      player: this.snapshotPlayer(session)
    });
    return session;
  }

  // ------------------------------------------------------------------ fantasma
  // Morrer em evento de chefe (120 s) ou no PvP (60 s): sem penalidade, vira fantasma que anda e
  // observa; depois da espera pode reviver onde morreu (ou continuar fantasma).
  virarFantasma(player, tipo, nowMs) {
    if (player.fantasma) return player.fantasma;
    const espera = tipo === "pvp" ? config.antiCheat.ghostPvpMs : config.antiCheat.ghostEventMs;
    player.fantasma = { tipo, liberaEm: nowMs + espera, pos: { ...player.pos } };
    player.hp = 0;
    return player.fantasma;
  }

  handleGhostStart(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const tipo = msg.kind === "pvp" ? "pvp" : "evento";
    const nowMs = Date.now();
    let ok = Boolean(player.fantasma);
    if (!ok && tipo === "pvp") ok = this.pvpManager.inCombat(player);  // levou golpe de jogador agora ha pouco
    if (!ok && tipo === "evento") ok = this.killManager.podeFantasmaEvento(player, nowMs);
    if (!ok) {
      this.antiCheat.flag(player, "fantasma sem motivo", { tipo });
      this.transport.send(socket, { type: "ghost_rejected", phase: "start", kind: tipo });
      return;
    }
    const f = this.virarFantasma(player, tipo, nowMs);
    this.transport.send(socket, { type: "ghost_started", kind: f.tipo, waitMs: Math.max(0, f.liberaEm - nowMs) });
  }

  handleGhostRevive(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player || !player.fantasma) return;
    const nowMs = Date.now();
    if (nowMs < player.fantasma.liberaEm) {
      this.transport.send(socket, {
        type: "ghost_rejected", phase: "revive", waitMs: player.fantasma.liberaEm - nowMs
      });
      return;
    }
    // revive onde morreu (nao onde o fantasma foi passear)
    player.pos = { ...player.fantasma.pos };
    player.fantasma = null;
    player.hp = 1;  // o proximo salvamento traz a vida que o jogo der
    this.antiCheat.clear(player.characterId);
    this.pvpManager.combatTag.delete(player.characterId);
    this.transport.send(socket, { type: "ghost_revived", pos: player.pos });
  }

  // Derruba as conexoes de uma conta (senha trocada / sair de todos os aparelhos)
  expulsarConta(accountId, motivo) {
    for (const p of this.playerManager.all()) {
      if (Number(p.accountId) !== Number(accountId) || !p.socket) continue;
      this.transport.send(p.socket, { type: "error", message: motivo });
      try { p.socket.close(4001, "sessao encerrada"); } catch (_) {}
    }
  }

  async removePlayer(socket) {
    const session = this.playerManager.removeSession(socket);
    if (!session) return;
    if (session.fantasma) {
      // saiu como fantasma: volta vivo onde morreu na proxima vez
      session.pos = { ...session.fantasma.pos };
      session.hp = Math.max(1, session.hp || 0);
      session.fantasma = null;
    }
    this.tradeManager.cancelForCharacter(session.characterId);
    this.antiCheat.clear(session.characterId);
    await this.saveManager.savePlayerState(session);
    this.broadcastMap(session.map, {
      type: "player_left",
      characterId: session.characterId
    });
  }

  snapshotPlayer(p) {
    return {
      characterId: p.characterId,
      name: p.name,
      className: p.className,
      level: p.level,
      hp: p.hp,
      mana: p.mana,
      diamonds: p.diamonds || 0,
      map: p.map,
      pos: p.pos,
      guildId: p.guildId
    };
  }

  playersNear(player, radius = Number.POSITIVE_INFINITY) {
    const players = this.playerManager.playersInMap(player.map);
    return players.filter((other) => {
      if (other.characterId === player.characterId) return false;
      if (!Number.isFinite(radius)) return true;
      const dx = other.pos.x - player.pos.x;
      const dy = other.pos.y - player.pos.y;
      return dx * dx + dy * dy <= radius * radius;
    });
  }

  sendMapSnapshot(player) {
    const players = this.playersNear(player).map((p) => this.snapshotPlayer(p));
    const bosses = this.entityManager.listBossesByMap(player.map);
    this.transport.send(player.socket, {
      type: "world_snapshot",
      players,
      bosses
    });
  }

  sendNearbySnapshot() {
    for (const player of this.playerManager.all()) {
      this.sendMapSnapshot(player);
    }
  }

  broadcastAll(payload) {
    for (const player of this.playerManager.all()) {
      this.transport.send(player.socket, payload);
    }
  }

  broadcastMap(mapId, payload) {
    for (const player of this.playerManager.playersInMap(mapId)) {
      this.transport.send(player.socket, payload);
    }
  }

  broadcastMapExcept(mapId, exceptCharacterId, payload) {
    for (const player of this.playerManager.playersInMap(mapId)) {
      if (player.characterId === exceptCharacterId) continue;
      this.transport.send(player.socket, payload);
    }
  }

  receiveMove(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const mapId = this.mapManager.exists(msg.map) ? msg.map : player.map;
    const pos = this.mapManager.clampPosition(mapId, msg.pos || {});
    this.playerManager.queueMove(player.characterId, mapId, pos);
  }

  async handleCharacterSave(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const state = msg.state && typeof msg.state === "object" ? msg.state : {};
    const nowMs = Date.now();
    // o que o cliente manda e conferido: nivel/xp/ouro com teto pelo tempo jogado, sem diamantes,
    // sem teleporte, vida dentro do maximo (antiCheatManager.sanitizeSave)
    const ok = this.antiCheat.sanitizeSave(player, state, nowMs, this.mapManager, this.pvpManager.inCombat(player));
    if (!ok) {
      this.transport.send(socket, { type: "character_saved", ok: false, reason: "save_too_fast" });
      return;
    }
    player.level = ok.level;
    player.xp = ok.xp;
    player.hp = ok.hp;
    player.mana = ok.mana;
    player.gold = ok.gold;
    player.pos = ok.pos;
    if (ok.skills) player.skills = ok.skills;
    player.lastSaveAcceptedAt = nowMs;
    await this.saveManager.savePlayerState(player);
    this.transport.send(socket, {
      type: "character_saved",
      ok: true,
      // o cliente pode corrigir o que foi cortado
      accepted: { level: player.level, xp: player.xp, gold: player.gold, diamonds: player.diamonds || 0, hp: player.hp }
    });
  }

  _safeInt(value, fallback, min, max) {
    const parsed = Number.parseInt(value, 10);
    if (!Number.isFinite(parsed)) return fallback;
    return Math.max(min, Math.min(max, parsed));
  }

  processMoves(nowMs) {
    for (const [characterId, move] of this.playerManager.drainPendingMoves()) {
      const player = this.playerManager.get(characterId);
      if (!player) continue;
      const previousMap = player.map;
      const mapChanged = previousMap !== move.map;
      const anti = mapChanged
        ? this.mapManager.canChangeMap(previousMap, player.pos, move.map, move.pos, config.antiCheat)
        : this.antiCheat.validateMove(characterId, move.pos, nowMs);
      if (!anti.ok && mapChanged) {
        this.antiCheat.flag(player, "troca de mapa sem portal", { de: previousMap, para: move.map });
      }
      // fantasma anda pelo mapa, mas nao troca de mapa (nem portal, nem cidade)
      if (anti.ok && player.fantasma && mapChanged) {
        anti.ok = false;
        anti.reason = "ghost_cannot_change_map";
      }
      if (!anti.ok) {
        this.transport.send(player.socket, {
          type: "anti_cheat_violation",
          reason: anti.reason
        });
        continue;
      }
      if (mapChanged) {
        this.antiCheat.clear(characterId);
        this.broadcastMapExcept(previousMap, player.characterId, {
          type: "player_left",
          characterId: player.characterId
        });
      }
      player.map = move.map;
      player.pos = move.pos;
      // renascer na cidade so acontece morrendo: o servidor cobra a morte (niveis, xp e 5% do ouro).
      // Assim "morrer" nao vira teleporte gratis, e um cliente que pule a penalidade nao ganha nada.
      if (anti.via === "respawn") this.aplicarMorte(player);
      if (mapChanged) {
        this.antiCheat.validateMove(characterId, move.pos, nowMs);
      }
      if (mapChanged) {
        this.sendMapSnapshot(player);
        this.broadcastMapExcept(player.map, player.characterId, {
          type: "player_joined",
          player: this.snapshotPlayer(player)
        });
      }
    }
  }

  handleChat(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    if (!this.chatManager.canTalk(player.characterId)) {
      this.transport.send(socket, {
        type: "chat_error",
        text: "Anti-flood: aguarde alguns segundos."
      });
      return;
    }
    const channel = ["global", "local", "guild"].includes(msg.channel) ? msg.channel : "global";
    const texto = String(msg.text || "").trim();
    if (!texto) return;
    const message = this.chatManager.buildMessage(channel, player.name, texto);
    if (channel === "local") {
      this.transport.send(socket, message);
      for (const near of this.playersNear(player, 420)) {
        this.transport.send(near.socket, message);
      }
      return;
    }
    if (channel === "guild" && !player.guildId) {
      this.transport.send(socket, { type: "chat_error", text: "Voce nao esta numa guilda." });
      return;
    }
    if (channel === "guild") {
      for (const p of this.playerManager.all()) {
        if (p.guildId === player.guildId) {
          this.transport.send(p.socket, message);
        }
      }
      return;
    }
    this.broadcastAll(message);
  }

  handlePvpAttack(socket, msg) {
    const attacker = this.playerManager.getBySocket(socket);
    if (!attacker) return;
    const defender = this.playerManager.get(Number(msg.targetCharacterId));
    if (!defender || defender.characterId === attacker.characterId) return;
    if (attacker.fantasma || defender.fantasma) return;  // fantasma nao ataca nem apanha
    if (defender.map !== attacker.map || (defender.hp || 0) <= 0) return;
    const check = this.antiCheat.checkAttack(attacker, defender.pos, Date.now());
    if (!check.ok) {
      this.transport.send(socket, { type: "pvp_attack_result", ok: false, reason: check.reason, targetCharacterId: defender.characterId });
      return;
    }
    const result = this.combatManager.attackPlayer(attacker, defender, this.antiCheat.attackContext(attacker, msg));
    this.transport.send(socket, { type: "pvp_attack_result", ...result, targetCharacterId: defender.characterId });
    if (result.ok && defender.hp <= 0) {
      // derrubado no PvP: vira fantasma por 60 s, sem penalidade (Mark, 2026-12-09)
      this.virarFantasma(defender, "pvp", Date.now());
    }
    if (result.ok) {
      this.transport.send(defender.socket, {
        type: "pvp_damage_taken",
        from: attacker.characterId,
        damage: result.damage,
        hp: defender.hp
      });
      this.broadcastMap(attacker.map, {
        type: "entity_hp_sync",
        characterId: defender.characterId,
        hp: defender.hp
      });
    }
  }

  // Abate de monstro avisado pelo jogo: o servidor confere e ele mesmo paga XP, ouro e drops
  async handleEnemyKill(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    if (player.fantasma) return;
    const nome = String(msg.enemy || "").slice(0, 60);
    const pos = msg.pos ? { x: Number(msg.pos.x), y: Number(msg.pos.y) } : null;
    const conf = this.killManager.conferir(player, nome, pos, Date.now());
    if (!conf.ok) {
      if (conf.reason !== "longe_demais") this.antiCheat.flag(player, "abate recusado", { monstro: nome, motivo: conf.reason });
      this.transport.send(socket, { type: "kill_rejected", enemy: nome, reason: conf.reason });
      return;
    }
    const r = this.killManager.recompensa(nome, conf.fonte);
    mmoRepo.addKill(player.characterId, nome).catch(() => null);
    KillManager.ganharXp(player, r.xp);
    player.gold = (player.gold || 0) + r.gold;
    for (const item of r.items) {
      await mmoRepo.addInventoryItem(player.characterId, item, 1).catch(() => null);
    }
    this.transport.send(socket, {
      type: "kill_reward", enemy: nome, pos, xp: r.xp, gold: r.gold, items: r.items,
      level: player.level, xpTotal: player.xp
    });
  }

  // Missao entregue no NPC: o servidor confere e paga (uma vez por personagem)
  async handleQuestComplete(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    if (player.fantasma) return;
    const questId = String(msg.questId || "").slice(0, 64);
    // uma missao por vez: duas mensagens juntas passavam pela espera de 30 s
    if (player.missaoEmAndamento) return;
    player.missaoEmAndamento = true;
    let r;
    try {
      r = await this.questManager.concluir(player, questId);
    } finally {
      player.missaoEmAndamento = false;
    }
    if (!r.ok) {
      if (r.reason !== "missao_ja_paga") this.antiCheat.flag(player, "missao recusada", { questId, motivo: r.reason });
      this.transport.send(socket, { type: "quest_rejected", questId, reason: r.reason, target: r.alvo || "" });
      return;
    }
    KillManager.ganharXp(player, r.xp);
    player.gold = (player.gold || 0) + r.gold;
    this.transport.send(socket, {
      type: "quest_reward", questId, xp: r.xp, gold: r.gold, items: r.items, level: player.level, xpTotal: player.xp
    });
  }

  handleBossAttack(socket, msg) {
    const attacker = this.playerManager.getBySocket(socket);
    if (!attacker) return;
    const boss = this.entityManager.getBoss(msg.bossId);
    if (!boss || boss.hp <= 0) return;
    const check = this.antiCheat.checkAttack(attacker, boss.pos, Date.now());
    if (!check.ok) {
      this.transport.send(socket, { type: "boss_attack_result", ok: false, reason: check.reason, bossId: msg.bossId });
      return;
    }
    const result = this.combatManager.attackBoss(attacker, msg.bossId, this.antiCheat.attackContext(attacker, msg));
    this.transport.send(socket, { type: "boss_attack_result", ...result, bossId: msg.bossId });
  }

  async handleProfessions(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const data = await this.professionManager.snapshot(player.characterId);
    this.transport.send(socket, { type: "professions_state", professions: data });
  }

  async handleCraftList(socket) {
    this.transport.send(socket, { type: "crafting_recipes", recipes: this.craftingManager.listRecipes() });
  }

  async handleCraftAttempt(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const result = await this.comOuroSincronizado(player, () => this.craftingManager.craft(player.characterId, String(msg.recipeCode || "")));
    this.transport.send(socket, { type: "crafting_result", ...result, gold: player.gold });
  }

  async handlePetsState(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const pets = await this.petManager.list(player.characterId);
    this.transport.send(socket, { type: "pets_state", pets });
  }

  async handlePetEquip(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const pets = await this.petManager.equip(player.characterId, Number(msg.characterPetId));
    this.transport.send(socket, { type: "pets_state", pets });
  }

  async handleMountsState(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const mounts = await this.mountManager.list(player.characterId);
    this.transport.send(socket, { type: "mounts_state", mounts });
  }

  async handleMountEquip(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const mounts = await this.mountManager.equip(player.characterId, Number(msg.characterMountId), {
      inCombat: false,
      inDungeon: false
    });
    this.transport.send(socket, { type: "mounts_state", mounts });
  }

  async handleDungeonsState(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const list = await this.dungeonManager.list();
    this.transport.send(socket, { type: "dungeons_state", dungeons: list });
  }

  async handleDungeonStart(socket, msg) {
    const leader = this.playerManager.getBySocket(socket);
    if (!leader) return;
    // so entra quem esta no mesmo mapa do lider (ninguem ganha recompensa de longe)
    const partyMembers = leader.partyId
      ? this.playerManager.all().filter((p) => p.partyId === leader.partyId && p.map === leader.map)
      : [leader];
    const started = await this.dungeonManager.startRun({
      dungeonCode: String(msg.dungeonCode || ""),
      leader,
      members: partyMembers
    });
    for (const member of partyMembers) {
      this.transport.send(member.socket, { type: "dungeon_started", ...started });
    }
  }

  async handleRankRequest(socket, msg) {
    const key = String(msg.rankKey || "top_level");
    const payload = await this.rankManager.get(key);
    this.transport.send(socket, { type: "rank_state", rankKey: key, rows: payload });
  }

  async handleMarketList(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    const filters = {
      category: msg.category ? String(msg.category) : undefined,
      rarity: msg.rarity ? String(msg.rarity) : undefined,
      itemId: msg.search ? String(msg.search) : undefined
    };
    const { listings, prices } = await this.marketManager.list(filters, player ? player.characterId : null);
    const payouts = player ? await this.marketManager.pendingPayouts(player.characterId) : { total: 0, sales: 0 };
    this.transport.send(socket, { type: "market_state", listings, prices, payouts, taxRate: this.marketManager.taxRate });
  }

  async handleMarketPrice(socket, msg) {
    const price = await this.marketManager.suggestedPrice(String(msg.itemId || ""));
    this.transport.send(socket, { type: "market_price", ...price });
  }

  async handleMarketCancel(socket, msg) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const result = await this.marketManager.cancelListing(Number(msg.listingId), player.characterId);
    this.transport.send(socket, { type: "market_cancel_result", ...result });
  }

  async handleMarketCollect(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const result = await this.comOuroSincronizado(player, () => this.marketManager.collectPayouts(player.characterId));
    this.transport.send(socket, { type: "market_collect_result", ...result, gold: player.gold });
  }

  aplicarMorte(player) {
    const perde = AntiCheatManager.niveisPerdidosNaMorte(player.level);
    player.level = Math.max(1, player.level - perde);
    player.xp = 0;
    player.gold = Math.floor((player.gold || 0) * 0.95);
    player.fantasma = null;
    player.hp = Math.max(1, player.hp || 0);
    this.pvpManager.combatTag.delete(player.characterId);  // o proximo salvamento traz a vida de volta
    this.transport.send(player.socket, { type: "death_penalty", levelsLost: perde, level: player.level });
  }

  // Operacao que mexe no ouro direto no banco (comprar, receber venda, criar item). Antes o ouro
  // so mudava no banco e o salvamento seguinte escrevia por cima o valor antigo da memoria: comprar
  // no mercado saia de graca e o vendedor perdia o que recebeu. Agora: grava a memoria, faz a
  // operacao e traz o ouro do banco de volta. Uma de cada vez por jogador.
  async comOuroSincronizado(player, operacao) {
    if (player.ocupadoOuro) throw new Error("Aguarde a operacao anterior.");
    player.ocupadoOuro = true;
    try {
      await this.saveManager.savePlayerState(player);
      return await operacao();
    } finally {
      const row = await mmoRepo.getCharacterGold(player.characterId).catch(() => null);
      if (row) player.gold = Number(row.gold);
      player.ocupadoOuro = false;
    }
  }

  async handleMarketCreate(socket, msg) {
    const seller = this.playerManager.getBySocket(socket);
    if (!seller) return;
    const listing = await this.marketManager.createListing({
      sellerCharacterId: seller.characterId,
      itemId: String(msg.itemId || "").slice(0, 80),
      quantity: Number(msg.quantity || 1),
      price: Number(msg.price || 0),
      rarity: String(msg.rarity || "common").slice(0, 24),
      category: String(msg.category || "misc").slice(0, 24)
    });
    this.transport.send(socket, { type: "market_listing_created", listing });
  }

  async handleMarketBuy(socket, msg) {
    const buyer = this.playerManager.getBySocket(socket);
    if (!buyer) return;
    const result = await this.comOuroSincronizado(buyer, () => this.marketManager.buy(Number(msg.listingId), buyer.characterId));
    this.transport.send(socket, { type: "market_buy_result", ...result, gold: buyer.gold });
  }

  async handleVipStatus(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const vip = await this.vipManager.status(player.accountId);
    this.transport.send(socket, { type: "vip_state", vip });
  }

  async handleAchievementsState(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const achievements = await this.achievementManager.list(player.characterId);
    this.transport.send(socket, { type: "achievements_state", achievements });
  }

  async handleSeasonState(socket) {
    const player = this.playerManager.getBySocket(socket);
    if (!player) return;
    const season = await this.seasonManager.activeSeason();
    if (!season) {
      this.transport.send(socket, { type: "season_state", season: null });
      return;
    }
    const progress = await mmoRepo.getSeasonProgress(player.characterId, season.id);
    this.transport.send(socket, { type: "season_state", season, progress });
  }

  async tick() {
    const nowMs = Date.now();
    this.processMoves(nowMs);
    this.sendNearbySnapshot();
    this.eventManager.tick(nowMs);

    const deadBosses = this.bossManager.tryFinalizeDeadBoss();
    for (const boss of deadBosses) {
      this.broadcastMap(boss.map, {
        type: "boss_defeated",
        bossId: boss.id,
        name: boss.name,
        contribution: boss.contribution
      });
    }

    const expiredRuns = this.dungeonManager.tick();
    for (const runId of expiredRuns) {
      await this.dungeonManager.finishRun(runId, false);
    }

    await this.rankManager.computeIfNeeded();

    if (nowMs - this.lastSaveTick >= config.saveIntervalMs) {
      this.lastSaveTick = nowMs;
      await this.saveManager.saveAll(this.playerManager.all());
      logger.info("Auto-save executado.");
    }
  }
}

module.exports = WorldService;
