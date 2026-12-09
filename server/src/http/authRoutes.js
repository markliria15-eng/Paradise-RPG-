const express = require("express");
const authService = require("../services/authService");

const router = express.Router();

// Limite de tentativas por IP (chute de senha e criacao de contas em massa).
const JANELA_MS = 10 * 60 * 1000;
const tentativas = new Map();
function limite(max) {
  return (req, res, next) => {
    const agora = Date.now();
    const chave = `${req.path}:${req.ip}`;
    const lista = (tentativas.get(chave) || []).filter((t) => agora - t < JANELA_MS);
    if (lista.length >= max) {
      return res.status(429).json({ ok: false, message: "Muitas tentativas. Aguarde alguns minutos." });
    }
    lista.push(agora);
    tentativas.set(chave, lista);
    if (tentativas.size > 20000) {
      for (const [k, v] of tentativas) if (!v.length || agora - v[v.length - 1] > JANELA_MS) tentativas.delete(k);
    }
    return next();
  };
}

router.post("/register", limite(8), async (req, res) => {
  try {
    const result = await authService.register(req.body);
    return res.status(201).json({ ok: true, ...result });
  } catch (err) {
    return res.status(400).json({ ok: false, message: err.message });
  }
});

router.post("/login", limite(20), async (req, res) => {
  try {
    const result = await authService.login(req.body);
    return res.status(200).json({ ok: true, ...result });
  } catch (err) {
    return res.status(401).json({ ok: false, message: err.message });
  }
});

// Pulseira de acesso no cabecalho "Authorization: Bearer <token>" (ou no corpo, campo token)
function tokenDe(req) {
  const h = String(req.get("authorization") || "");
  return h.toLowerCase().startsWith("bearer ") ? h.slice(7).trim() : String((req.body && req.body.token) || "");
}

router.post("/logout-all", limite(10), async (req, res) => {
  try {
    const accountId = await authService.logoutAll(tokenDe(req));
    const world = req.app.locals.world;
    if (world) world.expulsarConta(accountId, "Voce saiu de todos os aparelhos.");
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(401).json({ ok: false, message: err.message });
  }
});

router.post("/change-password", limite(8), async (req, res) => {
  try {
    const r = await authService.changePassword(tokenDe(req), req.body);
    const world = req.app.locals.world;
    if (world) world.expulsarConta(r.accountId, "A senha da conta foi trocada. Entre de novo.");
    return res.status(200).json({ ok: true, token: r.token });
  } catch (err) {
    return res.status(400).json({ ok: false, message: err.message });
  }
});

module.exports = router;

