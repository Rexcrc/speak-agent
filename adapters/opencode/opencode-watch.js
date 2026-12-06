// speak-agent OpenCode adapter.
// Reads the last finished answer from OpenCode's SQLite database and writes it
// to the speak-agent inbox. Zero model tokens: it does not ask the model to repeat.
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const net = require('node:net');
const { DatabaseSync } = require('node:sqlite');

const DB_PATH = process.env.OPENCODE_DB || path.join(os.homedir(), '.local', 'share', 'opencode', 'opencode.db');
const DATA_DIR = path.join(process.env.LOCALAPPDATA || os.homedir(), 'speak-agent');
const INBOX = process.env.SPEAK_AGENT_INBOX || path.join(DATA_DIR, 'inbox.txt');
const LOG_DIR = path.join(DATA_DIR, 'logs');
const LOG = path.join(LOG_DIR, 'opencode-watch.log');
const PORT = 47654;

fs.mkdirSync(DATA_DIR, { recursive: true });
fs.mkdirSync(LOG_DIR, { recursive: true });

function log(msg) {
  try { fs.appendFileSync(LOG, new Date().toTimeString().slice(0, 8) + ' ' + msg + '\n'); } catch {}
}

function clean(s) {
  return s
    .replace(/```[\s\S]*?```/g, ' ')
    .replace(/`([^`]+)`/g, '$1')
    .replace(/!\[[^\]]*\]\([^)]*\)/g, ' ')
    .replace(/\[([^\]]+)\]\([^)]*\)/g, '$1')
    .replace(/^#{1,6}\s+/gm, '')
    .replace(/(\*\*|__)(.*?)\1/g, '$2')
    .replace(/\*([^*\n]+)\*/g, '$1')
    .replace(/^\s*[-*+]\s+/gm, '')
    .replace(/^\s*\d+\.\s+/gm, '')
    .replace(/^\s*-{3,}\s*$/gm, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

let db = null;
function getDb() {
  if (!db) {
    db = new DatabaseSync(DB_PATH, { readOnly: true });
    try { db.exec('PRAGMA busy_timeout = 2000'); } catch {}
  }
  return db;
}
function resetDb() {
  try { if (db) db.close(); } catch {}
  db = null;
}

function latestIdle() {
  return getDb().prepare(
    "SELECT m.seq AS seq, m.session_id AS session_id, m.time_created AS time_created " +
    "FROM session_message m JOIN session_v2 s ON s.id = m.session_id " +
    "WHERE m.type = 'idle' AND s.parent_id IS NULL " +
    "ORDER BY m.time_created DESC LIMIT 1"
  ).get();
}

function textFromParts(messageId) {
  let rows;
  try {
    rows = getDb().prepare(
      "SELECT data FROM session_part WHERE message_id = ? AND type = 'text' ORDER BY ordinal"
    ).all(messageId);
  } catch { return ''; }
  let out = '';
  for (const r of rows) {
    try {
      const p = JSON.parse(r.data);
      if (p.text) out += (out ? '\n' : '') + p.text;
    } catch {}
  }
  return out;
}

function lastTextBefore(sessionId, seq) {
  const rows = getDb().prepare(
    "SELECT id, seq, data FROM session_message " +
    "WHERE session_id = ? AND type = 'assistant' AND seq < ? " +
    "ORDER BY seq DESC LIMIT 40"
  ).all(sessionId, seq);
  for (const r of rows) {
    let msg;
    try { msg = JSON.parse(r.data); } catch { continue; }
    if (!msg.time || !msg.time.completed) continue;
    let raw = '';
    if (Array.isArray(msg.content)) {
      raw = msg.content.filter(p => p.type === 'text' && p.text).map(p => p.text).join('\n');
    }
    if (!raw) raw = textFromParts(r.id);
    const t = clean(raw);
    if (t) return t;
  }
  return '';
}

let lastKey = '';
let lastText = '';

function poll() {
  try {
    const idle = latestIdle();
    if (!idle) return;
    const key = idle.session_id + '#' + idle.seq;
    if (key === lastKey) return;
    lastKey = key;
    const text = lastTextBefore(idle.session_id, idle.seq);
    if (!text) { log('idle ' + key + ' sin texto'); return; }
    if (text === lastText) { log('idle ' + key + ' repetido, skip'); return; }
    lastText = text;
    fs.writeFileSync(INBOX, text + '\n', 'utf8');
    log('WROTE ' + key + ' len=' + text.length);
  } catch (e) {
    log('ERR ' + e.message);
    resetDb();
  }
}

try {
  const idle = latestIdle();
  if (idle) {
    lastKey = idle.session_id + '#' + idle.seq;
    lastText = lastTextBefore(idle.session_id, idle.seq);
    log('START baseline ' + lastKey + ' len=' + lastText.length);
  } else {
    log('START sin idle');
  }
} catch (e) {
  log('START ERR ' + e.message);
  resetDb();
}

const instance = net.createServer();
instance.once('error', () => { log('YA HAY OTRA INSTANCIA'); process.exit(0); });
instance.listen(PORT, '127.0.0.1', () => {
  log('LISTEN pid=' + process.pid + ' db=' + DB_PATH);
  setInterval(poll, 1000);
});
