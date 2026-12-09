const guildRepo = require("../repositories/guildRepository");

class GuildManager {
  constructor() {
    this.invites = new Map();
  }

  async createGuild(ownerPlayer, name) {
    name = String(name || "").trim();
    if (!/^[A-Za-z0-9 _\-]{3,24}$/.test(name)) throw new Error("Nome de guilda invalido (3 a 24 letras/numeros).");
    if (ownerPlayer.guildId || (await guildRepo.guildOfCharacter(ownerPlayer.characterId))) {
      throw new Error("Voce ja esta numa guilda.");
    }
    const existing = await guildRepo.findByName(name);
    if (existing) {
      throw new Error("Nome de guilda indisponivel.");
    }
    const guild = await guildRepo.createGuild({
      ownerId: ownerPlayer.characterId,
      name
    });
    ownerPlayer.guildId = guild.id;
    return guild;
  }

  invite(inviterId, targetId) {
    this.invites.set(`${targetId}`, {
      inviterId,
      targetId,
      at: Date.now()
    });
  }

  popInvite(targetId) {
    const key = `${targetId}`;
    const invite = this.invites.get(key) || null;
    this.invites.delete(key);
    if (invite && Date.now() - invite.at > 5 * 60 * 1000) return null;  // convite vence em 5 min
    return invite;
  }

  // so lider (ou oficial) convida
  async podeConvidar(inviter) {
    const g = await guildRepo.guildOfCharacter(inviter.characterId);
    return Boolean(g && ["leader", "officer"].includes(g.role));
  }

  async joinByInvite(targetPlayer, guildId) {
    if (targetPlayer.guildId || (await guildRepo.guildOfCharacter(targetPlayer.characterId))) {
      throw new Error("Voce ja esta numa guilda.");
    }
    await guildRepo.addMember(guildId, targetPlayer.characterId, "member");
    targetPlayer.guildId = guildId;
  }

  async guildInfoByCharacter(characterId) {
    const guild = await guildRepo.guildOfCharacter(characterId);
    if (!guild) return null;
    const members = await guildRepo.members(guild.id);
    return { guild, members };
  }
}

module.exports = GuildManager;

