const path = require("path");
const dotenv = require("dotenv");

dotenv.config({ path: path.resolve(__dirname, "../.env") });

function intEnv(name, fallback) {
  const raw = process.env[name];
  if (!raw) return fallback;
  const parsed = Number.parseInt(raw, 10);
  return Number.isNaN(parsed) ? fallback : parsed;
}

const releaseAndroidDownloadUrl =
  "https://github.com/markliria15-eng/Paradise-RPG-/releases/latest/download/Paradise-RPG.apk";
const legacyPagesAndroidDownloadUrl =
  "https://markliria15-eng.github.io/Paradise-RPG-/downloads/Paradise-RPG.apk";

function androidDownloadUrl() {
  const raw = process.env.ANDROID_APK_URL;
  if (!raw || raw === legacyPagesAndroidDownloadUrl) {
    return releaseAndroidDownloadUrl;
  }
  if (
    raw.includes("/releases/download/v0.1.0/") ||
    raw.includes("/releases/download/v0.1.1/") ||
    raw.includes("/releases/download/v0.1.2/") ||
    raw.includes("/releases/download/v0.1.3/") ||
    raw.includes("/releases/download/v0.1.4/") ||
    raw.includes("/releases/download/v0.1.5/") ||
    raw.includes("/releases/download/v0.1.6/") ||
    raw.includes("/releases/download/v0.1.7/") ||
    raw.includes("/releases/download/v0.1.8/") ||
    raw.includes("/releases/download/v0.1.9/") ||
    raw.includes("/releases/download/v0.1.10/")
  ) {
    return releaseAndroidDownloadUrl;
  }
  return raw;
}

const env = process.env.NODE_ENV || "development";

// Em producao, segredo padrao = qualquer um consegue assinar um token e entrar na conta de outro.
if (env === "production" && (!process.env.JWT_SECRET || process.env.JWT_SECRET === "dev-secret")) {
  throw new Error("JWT_SECRET obrigatorio em producao (sem o valor padrao).");
}

module.exports = {
  env,
  httpHost: process.env.HOST || "0.0.0.0",
  httpPort: intEnv("PORT", 10000),
  wsPort: intEnv("WS_PORT", 8081),
  wsMode: process.env.WS_MODE || "shared",
  wsPath: process.env.WS_PATH || "/ws",
  jwtSecret: process.env.JWT_SECRET || "dev-secret",
  // pulseira de acesso curta; o servidor manda uma nova enquanto a pessoa joga (wsGateway)
  jwtExpires: process.env.JWT_EXPIRES || "1d",
  tokenRefreshMs: 6 * 60 * 60 * 1000,
  clientOrigin: process.env.CLIENT_ORIGIN || "*",
  androidDownloadUrl: androidDownloadUrl(),
  db: {
    url: process.env.DATABASE_URL || "",
    ssl: String(process.env.DB_SSL || "").toLowerCase() === "true",
    host: process.env.DB_HOST || "127.0.0.1",
    port: intEnv("DB_PORT", 5432),
    database: process.env.DB_NAME || "arcadia_mmo",
    user: process.env.DB_USER || "arcadia",
    password: process.env.DB_PASSWORD || "arcadia123"
  },
  dbConnectionTimeoutMs: intEnv("DB_CONNECTION_TIMEOUT_MS", 20000),
  dbMigrateAttempts: intEnv("DB_MIGRATE_ATTEMPTS", 8),
  dbMigrateRetryDelayMs: intEnv("DB_MIGRATE_RETRY_DELAY_MS", 5000),
  dbStartupAttempts: intEnv("DB_STARTUP_ATTEMPTS", 8),
  dbStartupRetryDelayMs: intEnv("DB_STARTUP_RETRY_DELAY_MS", 4000),
  saveIntervalMs: intEnv("SAVE_INTERVAL_MS", 20000),
  worldTickMs: intEnv("WORLD_TICK_MS", 100),
  chatFloodWindowMs: intEnv("CHAT_FLOOD_WINDOW_MS", 4000),
  chatFloodMaxMessages: intEnv("CHAT_FLOOD_MAX_MESSAGES", 5),
  // Limites anti-trapaca (generosos: cortam so o impossivel; numeros de data/enemies.json e quests).
  antiCheat: {
    // inventario/troca/mercado exigem o item no inventario do servidor (desligar so em teste local)
    strictInventory: String(process.env.ANTI_CHEAT_STRICT_INVENTORY || "true").toLowerCase() !== "false",
    // mais rapido legitimo: Arqueiro 220 px/s x (1 + botas/joias 0.25 + conjunto 0.03 + montaria 0.32
    // + pet + Agilidade 0.25) ~ 410 px/s; 480 da folga. Com 300 quem usava montaria era barrado.
    maxSpeedPerSec: intEnv("ANTI_CHEAT_MAX_SPEED", 480),
    moveSlack: 96,
    minSaveIntervalMs: 2000,
    maxSaveWindowSec: 600,
    // XP so vem do servidor (abates em killManager, missoes em questManager): o salvamento nao
    // sobe nivel nem xp. Ouro ainda tem credito para o que o jogo faz sozinho (venda para NPC,
    // bonus diarios, moedas do chao que chegam depois de um salvamento).
    xpPerSecBase: 0,
    xpPerSecPerLevel: 0,
    xpBurstBase: 0,
    xpBurstPerLevel: 0,
    goldPerSecBase: 2,
    goldPerSecPerLevel: 2,
    goldBurstBase: 3000,
    goldBurstPerLevel: 200,
    // xp de habilidade: ~8 por golpe (x1.3 da classe), golpe em area acerta varios; teto generoso
    ghostPvpMs: 60 * 1000,
    ghostEventMs: 120 * 1000,
    skillXpPerSec: 60,
    skillXpBurst: 1500,
    hpBase: 300,
    hpPerLevel: 150,
    manaBase: 300,
    manaPerLevel: 100,
    minAttackIntervalMs: 250,
    maxAttackRange: 700,
    maxSkillPower: 4.0,
    attackBase: 30,
    attackPerLevel: 15,
    portalRadius: 320,
    arrivalRadius: 420,
    socketBurst: 40,
    socketPerSec: 20,
    socketMaxDrops: 120,
    authTimeoutMs: 15000,
    wsMaxPayload: 16 * 1024,
    maxTradeItems: 12,
    maxStack: 9999,
    maxPrice: 1000000000
  }
};
