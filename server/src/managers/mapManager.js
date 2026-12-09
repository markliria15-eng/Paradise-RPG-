const fs = require("fs");
const path = require("path");

// A floresta guarda pontos em data/maps.json numa escala 4x menor que o mundo do jogo
// (scripts/main_partes/main_estado.gd FOREST_WORLD_SCALE; main_mundo.gd _map_data_point).
// O "spawn" de chegada de um portal ja vem em coordenadas do mundo (main.gd usa direto).
const ESCALA = { forest_boars: 4, world_reset: 4 };

// Onde o jogo poe quem renasce (main.gd _load_map): Eldoria e Valdoria novas usam pontos fixos
const PONTOS_RENASCER = {
  city_eldoria: [{ x: 2508, y: 2720 }],
  city_valdoria: [{ x: 627, y: 1096 }]
};

class MapManager {
  constructor() {
    this.maps = {
      forest_boars: { pvp: false, width: 8000, height: 6400, safe: false },
      world_reset: { pvp: false, width: 8000, height: 6400, safe: false }
    };
    this.loadMapsFromData();
  }

  loadMapsFromData() {
    const mapsPath = path.resolve(__dirname, "../../../data/maps.json");
    if (!fs.existsSync(mapsPath)) return;
    try {
      const data = JSON.parse(fs.readFileSync(mapsPath, "utf8"));
      for (const [mapId, mapData] of Object.entries(data)) {
        const size = Array.isArray(mapData.size) ? mapData.size : [2200, 1400];
        const width = Number(size[0]) || 2200;
        const height = Number(size[1]) || 1400;
        const safe = Boolean(mapData.safe);
        const k = ESCALA[mapId] || 1;
        const ponto = (v, e = 1) => (Array.isArray(v) ? { x: (Number(v[0]) || 0) * e, y: (Number(v[1]) || 0) * e } : null);
        this.maps[mapId] = {
          pvp: !safe,
          width,
          height,
          safe,
          spawn: ponto(mapData.spawn, k),
          renascer: [ponto(mapData.spawn, k), ...(PONTOS_RENASCER[mapId] || [])].filter(Boolean),
          portals: (Array.isArray(mapData.portals) ? mapData.portals : [])
            .map((p) => ({ target: String(p.target || ""), pos: ponto(p.pos, k), spawn: ponto(p.spawn) }))
            .filter((p) => p.target && p.pos)
        };
      }
    } catch (error) {
      // Keep fallback maps if the shared data file is not readable.
    }
  }

  exists(mapId) {
    return !!this.maps[mapId];
  }

  get(mapId) {
    return this.maps[mapId] || this.maps.forest_boars || this.maps.world_reset;
  }

  // world_reset e o mesmo lugar que a floresta (alias de compatibilidade)
  _mesmo(a, b) {
    const n = (m) => (m === "world_reset" ? "forest_boars" : m);
    return n(a) === n(b);
  }

  // Troca de mapa so vale passando por um portal (perto dele, chegando perto do destino dele)
  // ou renascendo no ponto de spawn de uma cidade segura. Qualquer outra e teleporte.
  canChangeMap(fromMap, fromPos, toMap, toPos, { portalRadius = 320, arrivalRadius = 420 } = {}) {
    const d = (a, b) => (a && b ? Math.hypot(a.x - b.x, a.y - b.y) : Infinity);
    if (this._mesmo(fromMap, toMap)) return { ok: true, via: "alias" };
    const origem = this.maps[fromMap];
    for (const p of (origem && origem.portals) || []) {
      if (!this._mesmo(p.target, toMap)) continue;
      if (d(fromPos, p.pos) <= portalRadius && (!p.spawn || d(toPos, p.spawn) <= arrivalRadius)) {
        return { ok: true, via: "portal" };
      }
    }
    const destino = this.maps[toMap];
    if (destino && destino.safe && (destino.renascer || []).some((r) => d(toPos, r) <= arrivalRadius)) {
      return { ok: true, via: "respawn" };
    }
    return { ok: false, reason: "map_change_without_portal" };
  }

  isPvpEnabled(mapId) {
    return this.get(mapId).pvp;
  }

  clampPosition(mapId, pos) {
    const map = this.get(mapId);
    return {
      x: Math.max(0, Math.min(map.width, Number(pos.x) || 0)),
      y: Math.max(0, Math.min(map.height, Number(pos.y) || 0))
    };
  }
}

module.exports = MapManager;
