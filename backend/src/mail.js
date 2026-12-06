'use strict';
// Parla con i server di posta (IMAP/SMTP). Le librerie si caricano solo quando servono:
// così il resto del backend si testa senza rete. Questo file NON è stato provato con caselle vere.
// `password` è una stringa (password per le app) oppure { accessToken } (OAuth2, XOAUTH2).
function credenziali(utente, password) {
  return typeof password === 'string' ? { user: utente, pass: password } : { user: utente, accessToken: password.accessToken };
}
function imap(cfg, utente, password) {
  const { ImapFlow } = require('imapflow');
  return new ImapFlow({ host: cfg.imap.host, port: cfg.imap.port, secure: cfg.imap.secure, auth: credenziali(utente, password), logger: false });
}
async function conImap(cfg, utente, password, fn) {
  const c = imap(cfg, utente, password);
  c.on('error', () => {});
  await c.connect();
  try { return await fn(c); } finally { await c.logout().catch(() => {}); }
}
const indirizzi = (l) => (l || []).map((x) => x.address).filter(Boolean).join(', ');

async function verifica(cfg, utente, password) {
  await conImap(cfg, utente, password, async () => true);
  return true;
}

async function elenca(cfg, utente, password, { cartella = 'INBOX', limite = 20, soloNonLette = false } = {}) {
  return conImap(cfg, utente, password, async (c) => {
    const lock = await c.getMailboxLock(cartella);
    try {
      const totale = c.mailbox.exists;
      if (!totale) return [];
      const da = Math.max(1, totale - Math.min(limite, 50) + 1);
      const out = [];
      for await (const m of c.fetch(`${da}:*`, { uid: true, envelope: true, flags: true })) {
        const letto = m.flags.has('\\Seen');
        if (soloNonLette && letto) continue;
        out.push({ uid: m.uid, da: indirizzi(m.envelope.from), a: indirizzi(m.envelope.to), oggetto: m.envelope.subject || '(senza oggetto)', data: m.envelope.date, letto, importante: m.flags.has('\\Flagged') });
      }
      return out.reverse();
    } finally { lock.release(); }
  });
}

async function leggi(cfg, utente, password, uid, cartella = 'INBOX') {
  const { simpleParser } = require('mailparser');
  return conImap(cfg, utente, password, async (c) => {
    const lock = await c.getMailboxLock(cartella);
    try {
      const m = await c.fetchOne(String(uid), { source: true, envelope: true }, { uid: true });
      if (!m) throw new Error('Mail non trovata');
      const p = await simpleParser(m.source);
      await c.messageFlagsAdd(String(uid), ['\\Seen'], { uid: true });
      return { uid, da: p.from?.text || '', a: p.to?.text || '', oggetto: p.subject || '(senza oggetto)', data: p.date, messageId: p.messageId || '', riferimenti: p.references || [], testo: (p.text || '').slice(0, 20000) };
    } finally { lock.release(); }
  });
}

async function invia(cfg, utente, password, { a, oggetto, testo, inRispostaA, riferimenti }) {
  const nodemailer = require('nodemailer');
  const t = nodemailer.createTransport({ host: cfg.smtp.host, port: cfg.smtp.port, secure: cfg.smtp.secure, auth: typeof password === 'string' ? { user: utente, pass: password } : { type: 'OAuth2', user: utente, accessToken: password.accessToken } });
  const info = await t.sendMail({ from: utente, to: a, subject: oggetto, text: testo, inReplyTo: inRispostaA || undefined, references: riferimenti || undefined });
  return { id: info.messageId };
}

// Cartella cestino: prima quella dichiarata dal server (\\Trash), poi i nomi piu' comuni; se manca la crea.
async function trovaCestino(c) {
  const lista = await c.list();
  const speciale = lista.find((m) => m.specialUse === '\\Trash');
  if (speciale) return speciale.path;
  const nomi = ['trash', 'bin', 'deleted items', 'deleted messages', 'cestino', 'posta eliminata', 'elementi eliminati'];
  const per_nome = lista.find((m) => nomi.includes(m.name.toLowerCase()) || nomi.some((n) => m.path.toLowerCase().endsWith('/' + n)));
  if (per_nome) return per_nome.path;
  await c.mailboxCreate('Trash');
  return 'Trash';
}
async function assicuraCartella(c, nome) {
  const lista = await c.list();
  if (!lista.some((m) => m.path === nome)) await c.mailboxCreate(nome);
  return nome;
}

// Esegue piu' azioni su INBOX con una sola connessione. lista: [{ uid, tipo, cartella }]
async function azioni(cfg, utente, password, lista) {
  if (!lista.length) return [];
  return conImap(cfg, utente, password, async (c) => {
    const lock = await c.getMailboxLock('INBOX');
    const esiti = [];
    try {
      const o = { uid: true };
      let cestino = null;
      for (const a of lista) {
        try {
          const uid = String(a.uid);
          if (a.tipo === 'segna_letto') await c.messageFlagsAdd(uid, ['\\Seen'], o);
          else if (a.tipo === 'importante') await c.messageFlagsAdd(uid, ['\\Flagged'], o);
          else if (a.tipo === 'sposta') await c.messageMove(uid, await assicuraCartella(c, a.cartella), o);
          else if (a.tipo === 'cestina') { cestino = cestino || await trovaCestino(c); await c.messageMove(uid, cestino, o); }
          else throw new Error('Azione sconosciuta');
          esiti.push({ uid: a.uid, ok: true });
        } catch (e) { esiti.push({ uid: a.uid, ok: false, errore: e.message }); }
      }
    } finally { lock.release(); }
    return esiti;
  });
}
async function azione(cfg, utente, password, uid, tipo, cartellaDest) {
  const [e] = await azioni(cfg, utente, password, [{ uid, tipo, cartella: cartellaDest }]);
  if (!e.ok) throw new Error(e.errore);
}

module.exports = { verifica, elenca, leggi, invia, azione, azioni };
