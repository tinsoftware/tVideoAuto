// MCP từ xa (src/mcp.js): trợ lý AI → Worker → Durable Object → máy nhà hỏi vòng (giả lập trong bộ nhớ)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import worker from '../src/worker.js';
import { McpRelay } from '../src/mcp.js';

const TOK = 'tva_' + 'a'.repeat(40), TOK2 = 'tva_' + 'b'.repeat(40);
function ns(env) {
  const rooms = new Map();
  return {
    rooms,
    idFromName: (n) => n,
    get: (id) => {
      if (!rooms.has(id)) rooms.set(id, new McpRelay({}, env));
      const o = rooms.get(id);
      return { fetch: (url, init) => o.fetch(new Request(url, init)) };
    },
  };
}
const mkEnv = () => { const env = { TVA_MCP_POLL_MS: 300, TVA_MCP_CALL_MS: 1500 }; env.MCP_RELAY = ns(env); return env; };
const post = (env, path, body, tok = TOK, h = {}) => worker.fetch(new Request('https://tvideoauto.tinsoftware.net' + path, {
  method: 'POST', headers: { 'content-type': 'application/json', ...(tok ? { authorization: 'Bearer ' + tok } : {}), ...h }, body: typeof body === 'string' ? body : JSON.stringify(body),
}), env);
const INIT = { jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2025-06-18' } };

/** máy nhà giả: hỏi vòng, trả lời mỗi lệnh bằng fn(body) */
async function home(env, fn, rounds = 3, tok = TOK) {
  for (let i = 0; i < rounds; i++) {
    const r = await post(env, '/api/v1/home/poll', { v: '1.0', pro: true }, tok);
    assert.equal(r.status, 200);
    const { reqs } = await r.json();
    for (const q of reqs) await post(env, '/api/v1/home/reply', { id: q.id, body: fn(q.body) }, tok);
  }
}
const echo = (b) => { const m = JSON.parse(b); return m.id === undefined ? '' : JSON.stringify({ jsonrpc: '2.0', id: m.id, result: { echo: m.method } }); };

test('mã sai / thiếu → 401; GET → 405; không có Durable Object → 503', async () => {
  const env = mkEnv();
  assert.equal((await post(env, '/mcp', INIT, '')).status, 401);
  assert.equal((await post(env, '/mcp', INIT, 'tva_short')).status, 401);
  assert.equal((await post(env, '/mcp/xyz', INIT, '')).status, 401);
  assert.equal((await post(env, '/api/v1/home/poll', {}, 'nope')).status, 401);
  const g = await worker.fetch(new Request('https://tvideoauto.tinsoftware.net/mcp', { headers: { authorization: 'Bearer ' + TOK } }), env);
  assert.equal(g.status, 405);
  assert.equal((await post({}, '/mcp', INIT)).status, 503);
  const o = await worker.fetch(new Request('https://tvideoauto.tinsoftware.net/mcp', { method: 'OPTIONS' }), env);
  assert.equal(o.status, 204); assert.match(o.headers.get('access-control-allow-headers'), /Authorization/);
});

test('máy nhà chưa kết nối → lỗi JSON-RPC dễ hiểu; thông báo → 202', async () => {
  const env = mkEnv();
  const r = await post(env, '/mcp', INIT);
  assert.equal(r.status, 200);
  const j = await r.json();
  assert.equal(j.id, 1); assert.equal(j.error.code, -32000); assert.match(j.error.message, /not connected/);
  assert.equal((await post(env, '/mcp', { jsonrpc: '2.0', method: 'notifications/initialized' })).status, 202);
});

test('chuyển lệnh về máy nhà và trả kết quả (Bearer và link /mcp/<mã>), mỗi mã một phòng', async () => {
  const env = mkEnv();
  await home(env, echo, 1);                       // máy nhà đã hỏi vòng → đang kết nối
  const h = home(env, echo, 4);
  const [a, b] = await Promise.all([post(env, '/mcp', INIT), post(env, '/mcp/' + TOK, { jsonrpc: '2.0', id: 'x', method: 'tools/list' }, '')]);
  await h;
  assert.deepEqual(await a.json(), { jsonrpc: '2.0', id: 1, result: { echo: 'initialize' } });
  assert.deepEqual(await b.json(), { jsonrpc: '2.0', id: 'x', result: { echo: 'tools/list' } });
  assert.equal(a.headers.get('access-control-allow-origin'), '*');
  assert.equal(env.MCP_RELAY.rooms.size, 1);
  // mã khác: phòng khác, máy nhà kia chưa kết nối
  const c = await (await post(env, '/mcp', INIT, TOK2)).json();
  assert.match(c.error.message, /not connected/);
  assert.equal(env.MCP_RELAY.rooms.size, 2);
  assert.ok(![...env.MCP_RELAY.rooms.keys()].some((k) => k.includes('aaaa')), 'phòng đặt theo SHA-256, không theo mã');
});

test('máy nhà không trả lời kịp → lỗi hết giờ; trả lời rỗng (thông báo) → 202', async () => {
  const env = mkEnv();
  await home(env, echo, 1);
  const r = post(env, '/mcp', { jsonrpc: '2.0', id: 7, method: 'tools/call' });
  const pr = await post(env, '/api/v1/home/poll', {});   // lấy lệnh nhưng không trả lời
  assert.equal((await pr.json()).reqs.length, 1);
  const j = await (await r).json();
  assert.equal(j.id, 7); assert.match(j.error.message, /did not answer/);
  const n = post(env, '/mcp', { jsonrpc: '2.0', method: 'notifications/cancelled' });
  await home(env, () => '', 1);
  assert.equal((await n).status, 202);
});

test('thân lệnh quá lớn → 413; JSON hỏng → -32700', async () => {
  const env = mkEnv();
  assert.equal((await post(env, '/mcp', 'x'.repeat(300 * 1024))).status, 413);
  assert.equal((await (await post(env, '/mcp', '{bad')).json()).error.code, -32700);
});
