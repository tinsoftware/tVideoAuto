// Bộ đếm tải lên YouTube dùng chung (src/ytq.js): nhiều máy cùng khoá Google → một tổng / ngày giờ Thái Bình Dương
import { test } from 'node:test';
import assert from 'node:assert/strict';
import worker from '../src/worker.js';
import { YtQuota, ptDay } from '../src/ytq.js';

const K = 'a'.repeat(64), K2 = 'b'.repeat(64);
function mkEnv(now) {
  const env = { YTQ_NOW: now };
  const rooms = new Map();
  env.YT_QUOTA = {
    idFromName: (n) => n,
    get: (id) => {
      if (!rooms.has(id)) rooms.set(id, new YtQuota(null, env));
      const o = rooms.get(id);
      return { fetch: (url, init) => o.fetch(new Request(url, init)) };
    },
  };
  return env;
}
const post = (env, body, k = K) => worker.fetch(new Request('https://tvideoauto.tinsoftware.net/api/v1/ytq', {
  method: 'POST', headers: { 'content-type': 'application/json', ...(k ? { authorization: 'Bearer ' + k } : {}) }, body: JSON.stringify(body),
}), env);

test('ptDay: ngày giờ Thái Bình Dương + giờ đặt lại', () => {
  // 07:30 UTC ngày 13/12 = 23:30 ngày 12/12 PT (PST, UTC−8) → đặt lại 08:00 UTC ngày 13/12
  assert.deepEqual(ptDay(new Date('2026-12-13T07:30:00Z')), { day: '2026-12-12', resetAt: '2026-12-13T08:00:00Z' });
  // mùa hè (PDT, UTC−7)
  assert.equal(ptDay(new Date('2026-07-01T06:59:00Z')).day, '2026-06-30');
  assert.equal(ptDay(new Date('2026-07-01T07:00:00Z')).resetAt, '2026-07-02T07:00:00Z');
});

test('khoá sai → 401; GET → 405; không có Durable Object → 503', async () => {
  const env = mkEnv('2026-12-13T12:00:00Z');
  assert.equal((await post(env, {}, '')).status, 401);
  assert.equal((await post(env, {}, 'xyz')).status, 401);
  assert.equal((await worker.fetch(new Request('https://x/api/v1/ytq', { headers: { authorization: 'Bearer ' + K } }), env)).status, 405);
  assert.equal((await post({}, {})).status, 503);
});

test('nhiều máy cộng chung; theo kênh, theo máy; hết hạn mức; kênh hết lượt; khoá khác tách riêng', async () => {
  const env = mkEnv('2026-12-13T12:00:00Z');
  await post(env, { ev: 'ok', ch: 'UC1', chn: 'Kênh 1', m: 'may-a', v: 'vid1' });
  await post(env, { ev: 'ok', ch: 'UC1', m: 'may-b', v: 'vid2' });
  await post(env, { ev: 'ok', ch: 'UC2', chn: 'Kênh 2', m: 'may-b' });
  let j = await (await post(env, {})).json();   // chỉ đọc
  assert.equal(j.day, '2026-12-13');
  assert.equal(j.total, 3);
  assert.deepEqual(j.m, { 'may-a': 1, 'may-b': 2 });
  assert.equal(j.ch.UC1.n, 2);
  assert.equal(j.ch.UC1.name, 'Kênh 1');
  assert.equal(j.quota, '');
  await post(env, { ev: 'quota', ch: 'UC2', m: 'may-a' });
  await post(env, { ev: 'limit', ch: 'UC2', m: 'may-a' });
  await post(env, { ev: 'bogus', ch: 'UC2' });
  j = await (await post(env, {})).json();
  assert.equal(j.total, 3);
  assert.ok(j.quota);
  assert.ok(j.ch.UC2.limit);
  assert.equal(j.recent.length, 5);
  assert.equal(j.recent[0].ev, 'limit');
  const j2 = await (await post(env, {}, K2)).json();
  assert.equal(j2.total, 0);
});

test('sang ngày mới (giờ PT) → đếm lại, giữ thống kê các ngày trước', async () => {
  const env = mkEnv('2026-12-13T07:00:00Z');   // 12/12 PT
  await post(env, { ev: 'ok', ch: 'UC1' });
  await post(env, { ev: 'quota' });
  env.YTQ_NOW = '2026-12-13T08:30:00Z';         // 13/12 PT
  const j = await (await post(env, { ev: 'ok', ch: 'UC1' })).json();
  assert.equal(j.day, '2026-12-13');
  assert.equal(j.total, 1);
  assert.equal(j.quota, '');
  assert.deepEqual(j.days, { '2026-12-12': 1, '2026-12-13': 1 });
});
