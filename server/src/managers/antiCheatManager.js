// Regras anti-trapaca do servidor. O cliente (Godot) ainda simula o combate contra monstros e o
// inventario fica no aparelho, entao o servidor nao consegue provar cada ganho; o que ele faz e
// nao aceitar o impossivel: teleporte, ganho de ouro/xp acima do que da para conseguir jogando,
// moeda premium vinda do cliente, ataque de longe ou rapido demais.
const config = require("../config");
const logger = require("../utils/logger");

const LIM = config.antiCheat;

function num(value, fallback) {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

function int(value, fallback, min, max) {
  const parsed = Number.parseInt(value, 10);
  if (!Number.isFinite(parsed)) return fallback;
  return Math.max(min, Math.min(max, parsed));
}

function dist(a, b) {
  const dx = num(a && a.x, 0) - num(b && b.x, 0);
  const dy = num(a && a.y, 0) - num(b && b.y, 0);
  return Math.sqrt(dx * dx + dy * dy);
}

// Mesma conta do jogo (scripts/player.gd niveis_perdidos_na_morte)
function niveisPerdidosNaMorte(nivel) {
  if (nivel < 5) return 0;
  return Math.min(nivel - 1, 1 + Math.floor(nivel / 25));
}

class AntiCheatManager {
  constructor() {
    this.lastPositions = new Map();
    this.flags = new Map(); // characterId -> { count, lastAt }
  }

  // Balde de distancia: enche com a velocidade maxima e tem um teto pequeno. Antes cada pacote
  // ganhava 32 px de folga, entao mandar muitos pacotes deixava andar ~3x mais rapido.
  validateMove(characterId, nextPos, nowMs, maxSpeedPerSec = LIM.maxSpeedPerSec) {
    const prev = this.lastPositions.get(characterId);
    if (!prev) {
      this.lastPositions.set(characterId, { pos: nextPos, at: nowMs, credito: LIM.moveSlack });
      return { ok: true };
    }
    const dt = Math.max(0, nowMs - prev.at);
    // teto fixo (folga + 1 s de caminhada): ficar parado nao junta credito para um salto grande
    const credito = Math.min(LIM.moveSlack + maxSpeedPerSec, prev.credito + (maxSpeedPerSec * dt) / 1000);
    const andou = dist(nextPos, prev.pos);
    if (andou > credito) {
      prev.at = nowMs;
      prev.credito = credito;
      return { ok: false, reason: "speed_or_teleport_hack" };
    }
    this.lastPositions.set(characterId, { pos: nextPos, at: nowMs, credito: credito - andou });
    return { ok: true };
  }

  clear(characterId) {
    this.lastPositions.delete(characterId);
  }

  // Registra uma suspeita (vai para o log; muitas seguidas podem virar ban manual).
  flag(player, reason, detail = {}) {
    const id = player.characterId;
    const entry = this.flags.get(id) || { count: 0, lastAt: 0 };
    entry.count += 1;
    entry.lastAt = Date.now();
    this.flags.set(id, entry);
    logger.warn(`[anti-cheat] personagem ${id} (${player.name}): ${reason}`, JSON.stringify(detail));
  }

  // ------------------------------------------------------------------ salvamento vindo do cliente
  // Devolve o estado aceito (o que passar do possivel e cortado) ou null se o pacote veio rapido demais.
  sanitizeSave(player, state, nowMs, mapManager, inCombat) {
    const last = player.lastSaveAcceptedAt || player.connectedAt || nowMs;
    const elapsedMs = nowMs - last;
    if (elapsedMs < LIM.minSaveIntervalMs) return null;
    const secs = Math.min(LIM.maxSaveWindowSec, elapsedMs / 1000);
    const out = {};
    const level = player.level || 1;

    // Creditos de xp e ouro: enchem com o tempo jogado e tem teto (um chefe de uma vez cabe; salvar
    // muitas vezes nao da credito extra). Nao recarregam enquanto o jogador esta desconectado.
    // comeca vazio a cada login: reconectar varias vezes nao enche o credito
    const enche = (atual, porSeg, teto) => Math.min(teto, (atual ?? 0) + porSeg * secs);
    const tetoXp = LIM.xpBurstBase + level * LIM.xpBurstPerLevel;
    player.xpCredito = enche(player.xpCredito, LIM.xpPerSecBase + level * LIM.xpPerSecPerLevel, tetoXp);
    const tetoGold = LIM.goldBurstBase + level * LIM.goldBurstPerLevel;
    player.goldCredito = enche(player.goldCredito, LIM.goldPerSecBase + level * LIM.goldPerSecPerLevel, tetoGold);

    // nivel e xp juntos: subir de nivel exige ter ganho o xp que falta (curva do cliente: 100 + nivel*80)
    const precisa = (lv) => 100 + lv * 80;
    const xpAntes = player.xp || 0;
    let newLevel = int(state.level, level, 1, 999);
    let xp = int(state.xp, xpAntes, 0, 999999999);
    if (newLevel > level + 1) {
      this.flag(player, "nivel subiu demais", { de: level, para: newLevel });
      newLevel = level + 1;
      xp = 0;
    }
    // nivel e xp nunca descem pelo salvamento: morte e abates o proprio servidor aplica, e um
    // salvamento atrasado (enviado antes da recompensa chegar) nao pode desfazer o que foi pago
    if (newLevel < level || (newLevel === level && xp < xpAntes)) {
      newLevel = level;
      xp = xpAntes;
    }
    let ganho = newLevel > level ? Math.max(0, precisa(level) - xpAntes) + xp : xp - xpAntes;
    if (ganho > player.xpCredito) {
      this.flag(player, "xp acima do possivel", { ganho, credito: Math.floor(player.xpCredito) });
      newLevel = level;
      xp = Math.min(precisa(level) - 1, xpAntes + Math.floor(player.xpCredito));
      ganho = xp - xpAntes;
    }
    player.xpCredito -= Math.max(0, ganho);
    out.level = newLevel;
    out.xp = xp;

    // ouro: gastar e livre; ganhar sai do credito (monstros, missoes, vendas para NPC)
    let gold = int(state.gold, player.gold || 0, 0, 999999999);
    const ganhoOuro = gold - (player.gold || 0);
    if (ganhoOuro > player.goldCredito) {
      this.flag(player, "ouro acima do possivel", { ganho: ganhoOuro, credito: Math.floor(player.goldCredito) });
      gold = (player.gold || 0) + Math.floor(player.goldCredito);
    }
    player.goldCredito -= Math.max(0, gold - (player.gold || 0));
    out.gold = gold;

    // diamantes (moeda premium) nunca vem do cliente: so o servidor da (VIP, compra, evento)
    if (state.diamonds !== undefined || state.diamantes !== undefined) {
      const enviado = int(state.diamonds ?? state.diamantes, 0, 0, 999999999);
      if (enviado > (player.diamonds || 0)) {
        this.flag(player, "diamantes enviados pelo cliente", { recebido: enviado, servidor: player.diamonds || 0 });
      }
    }

    // vida/mana: dentro do maximo possivel para o nivel; em combate PvP a vida do servidor manda
    out.hp = int(state.hp, player.hp, 0, LIM.hpBase + newLevel * LIM.hpPerLevel);
    if (inCombat && out.hp > player.hp) out.hp = player.hp;
    if (player.fantasma) out.hp = 0;  // fantasma: vida so volta revivendo
    out.mana = int(state.mana, player.mana, 0, LIM.manaBase + newLevel * LIM.manaPerLevel);

    // mapa e posicao so mudam pelo pacote "move" (com a checagem de velocidade e de portal)
    out.map = player.map;
    out.pos = player.pos;

    // habilidades: cada uma sobe no maximo 1 nivel por salvamento
    out.skills = this.sanitizeSkills(player, state.skills, secs);
    return out;
  }

  // Habilidades: xp total (curva do jogo, skill_progression_system.gd: 100 + nivel*25) so pode
  // crescer no ritmo de golpes possivel. Antes era +1 nivel por salvamento: 999 em meia hora.
  sanitizeSkills(player, skills, secs = 0) {
    if (!skills || typeof skills !== "object") return null;
    const atual = player.skills && typeof player.skills === "object" ? player.skills : {};
    const precisa = (lv) => 100 + lv * 25;
    const total = (lv, xp) => {
      let t = xp;
      for (let l = 10; l < lv; l++) t += precisa(l);
      return t;
    };
    const deTotal = (t) => {
      let lv = 10;
      while (t >= precisa(lv) && lv < 999) { t -= precisa(lv); lv += 1; }
      return { level: lv, xp: Math.floor(t) };
    };
    player.skillCredito = player.skillCredito || {};
    const result = {};
    for (const key of ["fighting", "distance", "magic", "protection"]) {
      const item = skills[key] && typeof skills[key] === "object" ? skills[key] : {};
      const velho = atual[key] && typeof atual[key] === "object" ? atual[key] : { level: 10, xp: 0 };
      const lvVelho = int(velho.level, 10, 1, 999);
      const tVelho = total(lvVelho, int(velho.xp, 0, 0, 999999999));
      const lvNovo = int(item.level, lvVelho, 1, 999);
      const tNovo = total(lvNovo, int(item.xp, 0, 0, precisa(lvNovo)));
      const cred = Math.min(LIM.skillXpBurst, (player.skillCredito[key] || 0) + LIM.skillXpPerSec * secs);
      const ganho = tNovo - tVelho;
      if (ganho <= 0) {
        result[key] = { level: lvVelho, xp: int(velho.xp, 0, 0, 999999999) };  // nao desce pelo salvamento
        player.skillCredito[key] = cred;
        continue;
      }
      const usa = Math.min(ganho, cred);
      if (ganho > cred) this.flag(player, `habilidade ${key} subiu demais`, { de: lvVelho, para: lvNovo });
      result[key] = deTotal(tVelho + usa);
      player.skillCredito[key] = cred - usa;
    }
    return result;
  }

  // ------------------------------------------------------------------ ataques
  // Cooldown minimo e alcance; o dano usa a forca do golpe dentro do limite das habilidades.
  checkAttack(attacker, targetPos, nowMs) {
    if ((attacker.hp || 0) <= 0) return { ok: false, reason: "attacker_dead" };
    if (nowMs - (attacker.lastAttackAt || 0) < LIM.minAttackIntervalMs) {
      return { ok: false, reason: "attack_too_fast" };
    }
    if (dist(attacker.pos, targetPos) > LIM.maxAttackRange) {
      this.flag(attacker, "ataque de longe demais", { distancia: Math.round(dist(attacker.pos, targetPos)) });
      return { ok: false, reason: "out_of_range" };
    }
    attacker.lastAttackAt = nowMs;
    return { ok: true };
  }

  attackContext(attacker, msg) {
    const level = attacker.level || 1;
    return {
      power: Math.max(0.1, Math.min(LIM.maxSkillPower, num(msg.power, 1.0))),
      baseAttack: Math.max(1, Math.min(LIM.attackBase + level * LIM.attackPerLevel, num(msg.baseAttack, 12)))
    };
  }
}

module.exports = AntiCheatManager;
module.exports.niveisPerdidosNaMorte = niveisPerdidosNaMorte;
module.exports.dist = dist;
