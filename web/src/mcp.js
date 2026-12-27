/**
 * MCP từ xa (GĐ2 – PRO, theo quy ước MCP chung tNetKit / tFolderAudit: JSON-RPC 2.0, POST /mcp, Bearer token, không SSE, thông báo → 202).
 * Trợ lý AI chạy trên web / điện thoại gọi  POST https://tvideoauto.tinsoftware.net/mcp  (Authorization: Bearer tva_…)
 * hoặc  POST /mcp/<tva_…>  (ứng dụng chỉ nhận một link) → Durable Object `McpRelay` (mỗi máy một phòng, tên = SHA-256 của mã)
 * → máy nhà (tVideoAuto bật "Nhận lệnh từ xa") hỏi vòng  POST /api/v1/home/poll, trả kết quả  POST /api/v1/home/reply.
 * Máy nhà xử lý mọi thứ (Pro, quyền thao tác, 2 bước xác nhận, nhật ký). Máy chủ KHÔNG lưu mã (chỉ băm để chọn phòng),
 * không lưu lệnh / kết quả (chỉ giữ trong bộ nhớ lúc chuyển), không đọc nội dung.
 */
export const TOKEN_RE = /^tva_[A-Za-z0-9]{40}$/;
const MAX_BODY = 256 * 1024;
const MAX_QUEUE = 20;
const ONLINE_MS = 75_000;   // máy nhà hỏi vòng ≤ 25 s / lần → quá 75 s coi như mất kết nối

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Authorization, Content-Type, Accept, Mcp-Session-Id, Mcp-Protocol-Version',
  'Access-Control-Expose-Headers': 'Mcp-Session-Id',
};
const jres = (o, status = 200, h = {}) => new Response(JSON.stringify(o), { status, headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...h } });
const rpcErr = (id, code, message) => jres({ jsonrpc: '2.0', id: id ?? null, error: { code, message } }, 200, CORS);

async function sha256hex(s) {
  const d = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, '0')).join('');
}
const bearer = (req) => { const m = /^Bearer\s+(\S+)$/i.exec(req.headers.get('authorization') || ''); return m ? m[1] : ''; };

async function readBody(req) {
  if (Number(req.headers.get('content-length') || 0) > MAX_BODY) return null;   // từ chối trước khi đọc
  const t = await req.text();
  return t.length > MAX_BODY ? null : t;
}
async function room(env, tok) {
  return env.MCP_RELAY.get(env.MCP_RELAY.idFromName(await sha256hex(tok)));
}

/** Định tuyến MCP từ xa; null = không phải đường dẫn của MCP */
export async function mcpRoute(req, env, p) {
  const isMcp = p === '/mcp' || p.startsWith('/mcp/');
  const isHome = p === '/api/v1/home/poll' || p === '/api/v1/home/reply';
  if (!isMcp && !isHome) return null;
  if (isMcp && req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  let tok = '';
  try {
    tok = isMcp && p.startsWith('/mcp/') ? decodeURIComponent(p.slice(5)) : bearer(req);
  } catch {
    tok = '';   // %E0… hỏng → coi như không có mã (401), không văng lỗi 500
  }
  if (!TOKEN_RE.test(tok)) {
    await new Promise((r) => setTimeout(r, 300));
    return jres({ error: 'invalid or missing bearer token' }, 401, { 'WWW-Authenticate': 'Bearer realm="tVideoAuto MCP"', ...(isMcp ? CORS : {}) });
  }
  if (req.method !== 'POST') return jres({ error: 'only POST is supported (no SSE stream)' }, 405, { Allow: 'POST', ...(isMcp ? CORS : {}) });
  if (!env.MCP_RELAY) return jres({ error: 'remote MCP is not available' }, 503);
  const body = await readBody(req);
  if (body === null) return jres({ error: 'request too large' }, 413);
  const stub = await room(env, tok);
  const r = await stub.fetch('https://relay' + (isMcp ? '/call' : p.slice(11)), { method: 'POST', body });
  if (!isMcp) return r;
  const h = new Headers(r.headers);
  for (const [k, v] of Object.entries(CORS)) h.set(k, v);
  return new Response(r.body, { status: r.status, headers: h });
}

/** Phòng chuyển lệnh của một máy nhà (Durable Object, chỉ dùng bộ nhớ) */
export class McpRelay {
  constructor(state, env = {}) {
    this.q = [];             // lệnh chờ máy nhà lấy: { id, body }
    this.waiters = [];       // lượt hỏi vòng đang chờ
    this.pending = new Map(); // id → hàm nhận kết quả
    this.seen = 0;           // lần cuối máy nhà hỏi vòng
    this.n = 0;
    this.pollWait = Number(env.TVA_MCP_POLL_MS) || 25_000;
    this.callWait = Number(env.TVA_MCP_CALL_MS) || 30_000;
  }

  async fetch(req) {
    const path = new URL(req.url).pathname;
    if (path === '/call') return this.call(await req.text());
    if (path === '/poll') return this.poll();
    if (path === '/reply') { let o = {}; try { o = JSON.parse(await req.text()); } catch { /* bỏ */ } return this.reply(o); }
    return jres({ error: 'not found' }, 404);
  }

  async call(body) {
    let msg;
    try { msg = JSON.parse(body); } catch { return rpcErr(null, -32700, 'Parse error'); }
    const one = Array.isArray(msg) ? msg.find((m) => m && m.id !== undefined) : msg;
    const id = one && one.id !== undefined ? one.id : undefined;
    if (Date.now() - this.seen > ONLINE_MS) {
      if (id === undefined) return new Response(null, { status: 202, headers: CORS });
      return rpcErr(id, -32000, 'tVideoAuto on the home computer is not connected. On that computer: tVideoAuto › Settings › AI assistant (MCP) › ' +
        'turn on "Receive commands remotely" (PRO) and keep tVideoAuto running.');
    }
    if (this.q.length >= MAX_QUEUE) return rpcErr(id, -32000, 'too many requests waiting for the home computer – try again shortly');
    const rid = `${++this.n}-${crypto.randomUUID().slice(0, 8)}`;
    const wait = id === undefined ? null : new Promise((res) => {
      const t = setTimeout(() => { this.pending.delete(rid); res(null); }, this.callWait);
      this.pending.set(rid, (b) => { clearTimeout(t); res(b); });
    });
    this.q.push({ id: rid, body });
    this.wake();
    if (!wait) return new Response(null, { status: 202, headers: CORS });
    const out = await wait;
    if (out === null) return rpcErr(id, -32000, 'the home computer did not answer in time (the job may still be running – check list_queue)');
    if (out === '') return new Response(null, { status: 202, headers: CORS });
    return new Response(out, { status: 200, headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...CORS } });
  }

  wake() {
    while (this.waiters.length && this.q.length) this.waiters.shift()(this.q.splice(0, 10));
  }

  async poll() {
    this.seen = Date.now();
    if (this.q.length) return jres({ reqs: this.q.splice(0, 10) });
    while (this.waiters.length) this.waiters.shift()([]);   // chỉ giữ một lượt hỏi vòng
    const reqs = await new Promise((res) => {
      const f = (r) => { clearTimeout(t); res(r); };
      const t = setTimeout(() => { const i = this.waiters.indexOf(f); if (i >= 0) this.waiters.splice(i, 1); res([]); }, this.pollWait);
      this.waiters.push(f);
    });
    this.seen = Date.now();
    return jres({ reqs });
  }

  reply(o) {
    const f = o && typeof o.id === 'string' ? this.pending.get(o.id) : undefined;
    if (f) { this.pending.delete(o.id); f(typeof o.body === 'string' ? o.body : ''); }
    return jres({ ok: !!f });
  }
}
