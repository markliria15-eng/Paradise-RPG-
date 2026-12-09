const PARTY_MAX = 5;

class PartyManager {
  constructor() {
    this.parties = new Map();
    this.invites = new Map();
    this.nextId = 1;
  }

  invite(leaderId, targetId) {
    if (leaderId === targetId) return;
    this.invites.set(targetId, { leaderId, targetId, at: Date.now() });
  }

  accept(targetId) {
    const invite = this.invites.get(targetId);
    if (!invite) return null;
    this.invites.delete(targetId);
    if (Date.now() - invite.at > 2 * 60 * 1000) return null;  // convite vence em 2 min
    let party = [...this.parties.values()].find((p) => p.leaderId === invite.leaderId);
    if (party && party.members.length >= PARTY_MAX && !party.members.includes(targetId)) return null;
    // ninguem fica em dois grupos (antes dava para entrar em varios e somar membros na masmorra)
    for (const [id, p] of this.parties.entries()) {
      if (p === party || !p.members.includes(targetId)) continue;
      p.members = p.members.filter((m) => m !== targetId);
      if (p.leaderId === targetId && p.members.length > 0) p.leaderId = p.members[0];
      if (p.members.length === 0) this.parties.delete(id);
    }
    if (!party) {
      party = { id: this.nextId++, leaderId: invite.leaderId, members: [invite.leaderId] };
      this.parties.set(party.id, party);
    }
    if (!party.members.includes(targetId)) {
      party.members.push(targetId);
    }
    return party;
  }

  leave(characterId) {
    for (const [partyId, party] of this.parties.entries()) {
      if (!party.members.includes(characterId)) continue;
      party.members = party.members.filter((id) => id !== characterId);
      if (party.leaderId === characterId && party.members.length > 0) {
        party.leaderId = party.members[0];
      }
      if (party.members.length === 0) {
        this.parties.delete(partyId);
      }
      return party;
    }
    return null;
  }
}

module.exports = PartyManager;

