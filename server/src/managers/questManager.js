// O servidor paga as missoes (XP, ouro e itens de data/quests.json), uma vez por personagem.
// Confere: missao existe, nao foi paga antes, a anterior ("requires") foi feita, o jogador esta
// no mapa do NPC e os abates pedidos foram pagos pelo servidor (character_kills).
// Itens de "coletar" (tambem vem de profissoes e lojas do jogo) e conversas nao tem registro no
// servidor: nao sao conferidos. O ganho maximo disso e limitado (cada missao paga uma vez so).
const fs = require("fs");
const path = require("path");
const mmoRepo = require("../repositories/mmoRepository");
const logger = require("../utils/logger");

const normaliza = (m) => (m === "world_reset" ? "forest_boars" : m);

class QuestManager {
  constructor({ intervaloMs = 30000 } = {}) {
    this.intervaloMs = intervaloMs;
    this.quests = {};
    try {
      const base = path.resolve(__dirname, "../../../data");
      this.quests = JSON.parse(fs.readFileSync(path.join(base, "quests.json"), "utf8"));
    } catch (err) {
      logger.error(`questManager: dados das missoes nao carregaram (${err.message}); missoes nao serao pagas`);
    }
  }

  async concluir(player, questId, nowMs = Date.now()) {
    const q = this.quests[questId];
    if (!q) return { ok: false, reason: "missao_desconhecida" };
    if (player.ultimaMissaoEm && nowMs - player.ultimaMissaoEm < this.intervaloMs) {
      return { ok: false, reason: "missoes_rapidas_demais" };
    }
    if (q.map && normaliza(String(q.map)) !== normaliza(player.map)) return { ok: false, reason: "fora_do_mapa_da_missao" };
    if (await mmoRepo.isQuestDone(player.characterId, questId)) return { ok: false, reason: "missao_ja_paga" };
    if (q.requires && !(await mmoRepo.isQuestDone(player.characterId, String(q.requires)))) {
      return { ok: false, reason: "falta_missao_anterior" };
    }
    const objetivos = Array.isArray(q.objectives) ? q.objectives : [];
    const matar = objetivos.filter((o) => o.type === "kill");
    if (matar.length) {
      const abates = (await mmoRepo.getKills(player.characterId)) || {};
      for (const o of matar) {
        if ((abates[o.target] || 0) < Number(o.amount || 1)) return { ok: false, reason: "faltam_abates", alvo: o.target };
      }
    }
    if (!(await mmoRepo.markQuestDone(player.characterId, questId))) return { ok: false, reason: "missao_ja_paga" };
    player.ultimaMissaoEm = nowMs;
    const r = q.rewards || {};
    const items = (Array.isArray(r.items) ? r.items : []).map(String);
    for (const item of items) await mmoRepo.addInventoryItem(player.characterId, item, 1);
    return { ok: true, xp: Math.floor(Number(r.xp) || 0), gold: Math.floor(Number(r.ouro) || 0), items };
  }
}

module.exports = QuestManager;
