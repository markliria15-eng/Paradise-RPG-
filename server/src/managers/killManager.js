// O servidor paga os abates de monstros (XP, ouro e drops).
//
// Os monstros vivem no jogo (no aparelho); o servidor nao os simula. Para o jogo modificado nao
// inventar recompensa, cada abate e avisado ao servidor, que confere:
//   - o monstro existe e aparece no mapa onde o jogador esta (spawns de data/maps.json, lacaios
//     de chefe em data/game_rules.json -> chefes, chefes de evento em -> chefes_evento);
//   - o jogador esta perto de onde o monstro morreu;
//   - nao matou mais do que o mapa tem: cada tipo de monstro tem um "balde" do tamanho da
//     quantidade dele no mapa, que enche no ritmo em que ele renasce no jogo;
//   - o monstro nao e muito mais forte que o jogador.
// E entao o proprio servidor rola a recompensa a partir de data/enemies.json.
const fs = require("fs");
const path = require("path");
const logger = require("../utils/logger");

// Mesmo valor do jogo (scripts/main_partes/main_estado.gd ENEMY_RESPAWN_MULTIPLIER)
const MULT_RENASCER = 3.5;
const FOLGA_RITMO = 1.15;

function lerJson(nome) {
  const p = path.resolve(__dirname, "../../../data", nome);
  return JSON.parse(fs.readFileSync(p, "utf8"));
}

const normaliza = (m) => (m === "world_reset" ? "forest_boars" : m);

class KillManager {
  constructor({ maxNivelAcima = 20, alcance = 1000 } = {}) {
    this.maxNivelAcima = maxNivelAcima;
    this.alcance = alcance;
    this.baldes = new Map(); // "char|mapa|monstro" -> { fichas, at }
    this.janelasEvento = new Map(); // "char|mapa" -> inicio da janela do evento (ms)
    this.fontes = {}; // mapa -> monstro -> { cap, porSeg, evento }
    this.inimigos = {};
    this.pronto = false;
    try {
      this.inimigos = lerJson("enemies.json");
      const mapas = lerJson("maps.json");
      const regras = lerJson("game_rules.json");
      this._montar(mapas, regras);
      this.pronto = true;
    } catch (err) {
      // sem os dados o servidor nao paga abate nenhum (falha fechada) e avisa
      logger.error(`killManager: dados do jogo nao carregaram (${err.message}); abates nao serao pagos`);
    }
  }

  _renascerSeg(nome, spawn) {
    const d = this.inimigos[nome] || {};
    const chefe = Boolean(d.boss) || Boolean(spawn.boss);
    const mult = chefe ? 1 : MULT_RENASCER;
    if (spawn.respawn != null) return Math.max(4, Number(spawn.respawn) * mult);
    const nivel = Number(d.level) || 1;
    if (chefe) return 80 + nivel * 5;
    return Math.min(80, Math.max(8, 6 + nivel * 2.5)) * mult;
  }

  _somar(mapa, nome, cap, porSeg, extra = {}) {
    this.fontes[mapa] = this.fontes[mapa] || {};
    const f = this.fontes[mapa][nome] || { cap: 0, porSeg: 0 };
    f.cap += cap;
    f.porSeg += porSeg;
    Object.assign(f, extra);
    this.fontes[mapa][nome] = f;
  }

  _montar(mapas, regras) {
    for (const [mapaId, dados] of Object.entries(mapas)) {
      const mapa = normaliza(mapaId);
      if (mapa !== mapaId && mapas[mapa]) continue; // alias: usa os dados do mapa de verdade
      for (const s of dados.spawns || []) {
        const nome = String(s.enemy || "");
        if (!nome) continue;
        const n = Math.max(1, Number(s.count) || 1);
        this._somar(mapa, nome, n, n / this._renascerSeg(nome, s));
      }
    }
    // chefes de evento: um por intervalo minimo, no mapa do evento, com bonus
    for (const [nome, c] of Object.entries(regras.chefes_evento || {})) {
      const mapa = normaliza(String(c.mapa || ""));
      const intervalo = Math.max(60, Number(c.intervalo_min_s) || 3600);
      this._somar(mapa, nome, 1, 1 / intervalo, { evento: c });
    }
    // lacaios: o chefe invoca "inimigo" x qtd a cada recarga_s, onde o chefe aparece
    for (const [chefe, c] of Object.entries(regras.chefes || {})) {
      for (const a of c.ataques || []) {
        if (String(a.tipo) !== "invocar" || !a.inimigo) continue;
        const qtd = Math.max(1, Number(a.qtd || a.quantidade || a.count || 1));
        const recarga = Math.max(4, Number(a.recarga_s) || 12);
        for (const [mapa, lista] of Object.entries(this.fontes)) {
          if (!lista[chefe]) continue;
          this._somar(mapa, String(a.inimigo), qtd * 2, qtd / recarga);
        }
      }
    }
  }

  // Confere o abate e gasta uma ficha do balde. Devolve { ok, reason, fonte }.
  conferir(player, nome, pos, nowMs) {
    if (!this.pronto) return { ok: false, reason: "dados_indisponiveis" };
    const dados = this.inimigos[nome];
    if (!dados) return { ok: false, reason: "monstro_desconhecido" };
    const mapa = normaliza(player.map);
    const fonte = (this.fontes[mapa] || {})[nome];
    if (!fonte) return { ok: false, reason: "monstro_fora_do_mapa" };
    if (!pos || !Number.isFinite(pos.x) || !Number.isFinite(pos.y)) return { ok: false, reason: "posicao_invalida" };
    if (!player.pos || Math.hypot(pos.x - player.pos.x, pos.y - player.pos.y) > this.alcance) {
      return { ok: false, reason: "longe_demais" };
    }
    if ((Number(dados.level) || 1) > (player.level || 1) + this.maxNivelAcima) {
      return { ok: false, reason: "monstro_forte_demais" };
    }
    if (fonte.evento && (player.level || 1) < Number(fonte.evento.nivel_minimo_jogador || 0)) {
      return { ok: false, reason: "evento_acima_do_nivel" };
    }
    const chave = `${player.characterId}|${mapa}|${nome}`;
    const b = this.baldes.get(chave) || { fichas: fonte.cap, at: nowMs };
    b.fichas = Math.min(fonte.cap, b.fichas + ((nowMs - b.at) / 1000) * fonte.porSeg * FOLGA_RITMO);
    b.at = nowMs;
    if (b.fichas < 1) {
      this.baldes.set(chave, b);
      return { ok: false, reason: "abates_demais" };
    }
    b.fichas -= 1;
    this.baldes.set(chave, b);
    return { ok: true, fonte };
  }

  // Morrer "no evento de chefe" (fantasma sem penalidade) so vale onde ha chefe de evento, no nivel
  // do evento e dentro de uma janela do tamanho do evento (dura_s), uma por intervalo minimo.
  // O evento acontece so no jogo; isto impede usar "morri no evento" para escapar de toda morte.
  podeFantasmaEvento(player, nowMs) {
    const mapa = normaliza(player.map);
    const fonte = Object.values(this.fontes[mapa] || {}).find((f) => f.evento);
    if (!fonte) return false;
    const c = fonte.evento;
    if ((player.level || 1) < Number(c.nivel_minimo_jogador || 0)) return false;
    const chave = `${player.characterId}|${mapa}`;
    const inicio = this.janelasEvento.get(chave);
    const dura = Number(c.dura_s || 600) * 1000;
    const intervalo = Number(c.intervalo_min_s || 2700) * 1000;
    if (inicio != null && nowMs - inicio <= dura) return true;
    if (inicio != null && nowMs - inicio < intervalo) return false;
    this.janelasEvento.set(chave, nowMs);
    return true;
  }

  // Rola a recompensa como o jogo (scripts/drop_system.gd roll) + bonus de chefe de evento
  recompensa(nome, fonte, rnd = Math.random) {
    const d = this.inimigos[nome] || {};
    const faixa = Array.isArray(d.ouro) ? d.ouro : [Number(d.ouro) || 0, Number(d.ouro) || 0];
    const a = Number(faixa[0]) || 0;
    const z = Number(faixa[1]) || a;
    let xp = Math.floor(Number(d.xp) || 0);
    let gold = a + Math.floor(rnd() * (z - a + 1));
    const items = [];
    for (const e of d.drops || []) {
      if (e && e.item && rnd() <= Number(e.chance || 0)) items.push(String(e.item));
    }
    const ev = fonte && fonte.evento;
    if (ev) {
      xp += Math.floor(xp * (Number(ev.bonus_xp_mult || 1) - 1));
      gold += Math.floor(((a + z) / 2) * (Number(ev.bonus_ouro_mult || 1) - 1));
    }
    return { xp, gold, items };
  }
}

// Mesma curva do jogo (scripts/player.gd gain_xp / xp_to_next_level)
function ganharXp(player, quanto) {
  player.xp = (player.xp || 0) + quanto;
  let precisa = 100 + player.level * 80;
  while (player.xp >= precisa) {
    player.xp -= precisa;
    player.level += 1;
    precisa = 100 + player.level * 80;
  }
}

module.exports = KillManager;
module.exports.ganharXp = ganharXp;
