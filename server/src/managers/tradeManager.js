const tradeRepo = require("../repositories/tradeRepository");
const mmoRepo = require("../repositories/mmoRepository");
const itemValue = require("../utils/itemValue");
const config = require("../config");

const PEDIDO_VALE_MS = 60000;

// Troca entre jogadores. O servidor confere a oferta (itens que existem, quantidade valida) e, no
// fim, passa os itens de um inventario para o outro de verdade (antes so gravava um log e o cliente
// criava os itens: dava para "oferecer" o que nao tinha).
class TradeManager {
  constructor() {
    this.requests = new Map();
    this.activeTrades = new Map();
  }

  request(fromPlayer, toPlayer) {
    const key = `${fromPlayer.characterId}:${toPlayer.characterId}`;
    this.requests.set(key, {
      from: fromPlayer.characterId,
      to: toPlayer.characterId,
      at: Date.now()
    });
  }

  hasRequest(fromId, toId) {
    const key = `${fromId}:${toId}`;
    const req = this.requests.get(key);
    if (!req) return false;
    if (Date.now() - req.at > PEDIDO_VALE_MS) {
      this.requests.delete(key);
      return false;
    }
    return true;
  }

  consumeRequest(fromId, toId) {
    this.requests.delete(`${fromId}:${toId}`);
  }

  openTrade(playerA, playerB) {
    if (this.getTradeByCharacter(playerA.characterId) || this.getTradeByCharacter(playerB.characterId)) {
      return null;  // ninguem fica em duas trocas ao mesmo tempo
    }
    const id = `${Math.min(playerA.characterId, playerB.characterId)}:${Math.max(playerA.characterId, playerB.characterId)}`;
    const trade = {
      id,
      a: playerA.characterId,
      b: playerB.characterId,
      offerA: [],
      offerB: [],
      confirmA: false,
      confirmB: false,
      startedAt: Date.now()
    };
    this.activeTrades.set(id, trade);
    return trade;
  }

  getTradeByCharacter(characterId) {
    for (const trade of this.activeTrades.values()) {
      if (trade.a === characterId || trade.b === characterId) {
        return trade;
      }
    }
    return null;
  }

  // [{itemId, amount}] limpo: so itens que existem, quantidade inteira positiva, sem repetir.
  sanitizeOffer(items) {
    const lim = config.antiCheat;
    if (!Array.isArray(items)) return [];
    const total = new Map();
    for (const raw of items.slice(0, lim.maxTradeItems * 2)) {
      if (!raw || typeof raw !== "object") continue;
      const itemId = String(raw.itemId ?? raw.item_id ?? raw.id ?? "").slice(0, 80);
      const amount = Math.floor(Number(raw.amount ?? raw.quantity ?? 1));
      if (!itemId || !itemValue.itemExists(itemId) || !(amount > 0) || amount > lim.maxStack) continue;
      total.set(itemId, Math.min(lim.maxStack, (total.get(itemId) || 0) + amount));
    }
    return [...total.entries()].slice(0, lim.maxTradeItems).map(([itemId, amount]) => ({ itemId, amount }));
  }

  updateOffer(characterId, items) {
    const trade = this.getTradeByCharacter(characterId);
    if (!trade) return null;
    const offer = this.sanitizeOffer(items);
    if (trade.a === characterId) trade.offerA = offer;
    else trade.offerB = offer;
    trade.confirmA = false;
    trade.confirmB = false;
    return trade;
  }

  confirm(characterId) {
    const trade = this.getTradeByCharacter(characterId);
    if (!trade) return { done: false, trade: null };
    if (trade.a === characterId) trade.confirmA = true;
    if (trade.b === characterId) trade.confirmB = true;
    return { done: trade.confirmA && trade.confirmB, trade };
  }

  // Passa os itens de verdade. Se algum lado nao tiver o que ofereceu, desfaz tudo e cancela.
  async finalize(trade) {
    this.activeTrades.delete(trade.id);
    const strict = config.antiCheat.strictInventory;
    const tirados = [];
    let ok = true;
    for (const [dono, oferta] of [[trade.a, trade.offerA], [trade.b, trade.offerB]]) {
      for (const it of oferta) {
        const tirou = await mmoRepo.removeInventoryItem(dono, it.itemId, it.amount).catch(() => false);
        if (tirou) tirados.push([dono, it]);
        else if (strict) { ok = false; break; }
      }
      if (!ok) break;
    }
    if (!ok) {
      for (const [dono, it] of tirados) await mmoRepo.addInventoryItem(dono, it.itemId, it.amount);
      return { ok: false, reason: "item_missing" };
    }
    // so passa o que saiu de fato de um inventario (nunca cria item do nada)
    for (const [dono, it] of tirados) {
      await mmoRepo.addInventoryItem(dono === trade.a ? trade.b : trade.a, it.itemId, it.amount);
    }
    await tradeRepo.appendTradeLog({
      actorA: trade.a,
      actorB: trade.b,
      payload: {
        offerA: trade.offerA,
        offerB: trade.offerB,
        startedAt: trade.startedAt,
        finishedAt: Date.now()
      }
    });
    return { ok: true };
  }

  cancelForCharacter(characterId) {
    const trade = this.getTradeByCharacter(characterId);
    if (!trade) return null;
    this.activeTrades.delete(trade.id);
    return trade;
  }
}

module.exports = TradeManager;
