// Link chia sẻ / rút gọn: bit.ly, t.co, tiktok.com/t/, instagram.com/share/, fxtwitter… (máy chủ giả, không cần mạng)
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import worker from '../src/worker.js';
import { isShortener, unshorten } from '../src/short.js';
import { parseTikTokUrl } from '../src/tiktok.js';
import { parseXUrl } from '../src/x.js';
import { parseIgUrl, expandIg } from '../src/meta.js';
import { parseFbUrl } from '../src/fb.js';

let srv, base;
before(async () => {
  srv = http.createServer((req, res) => {
    const u = req.url;
    const go = (loc) => { res.writeHead(301, { location: loc }); res.end(); };
    if (u === '/bit.ly/abc') return go('https://tinyurl.com/xyz');            // rút gọn lồng rút gọn
    if (u === '/tinyurl.com/xyz') return go('https://vimeo.com/123456');
    if (u === '/t.co/refresh') { res.writeHead(200, { 'content-type': 'text/html' }); return res.end('<meta http-equiv="refresh" content="0;URL=https://example.org/page">'); }
    if (u === '/bit.ly/loop') return go('https://bit.ly/loop');
    if (u === '/share/reel/ShAbC123') return go('/reel/RealCode99/?igsh=1');
    if (u === '/share/LoginX1') return go('/accounts/login/?next=%2Freel%2FNextCode7%2F');
    res.writeHead(404); res.end();
  });
  await new Promise((r) => srv.listen(0, '127.0.0.1', r));
  base = 'http://127.0.0.1:' + srv.address().port;
});
after(() => srv.close());

test('nhận link rút gọn chung', () => {
  assert.equal(isShortener('https://bit.ly/abc'), true);
  assert.equal(isShortener('https://t.co/xYz12'), true);
  assert.equal(isShortener('https://bit.ly/'), false);
  assert.equal(isShortener('https://www.tiktok.com/@a/video/1'), false);
});

test('mở link rút gọn (cả rút gọn lồng nhau, meta refresh), không chạy vòng', async () => {
  assert.equal(await unshorten('https://bit.ly/abc', { base }), 'https://vimeo.com/123456');
  assert.equal(await unshorten('https://t.co/refresh', { base }), 'https://example.org/page');
  await assert.rejects(unshorten('https://bit.ly/loop', { base }), (e) => e.code === 'notfound');
});

test('link chia sẻ của từng nền tảng', async () => {
  assert.deepEqual(parseTikTokUrl('https://www.tiktok.com/t/ZSabc123/'), { short: 'https://www.tiktok.com/t/ZSabc123/' });
  assert.deepEqual(parseXUrl('https://fxtwitter.com/a/status/1234567890'), { id: '1234567890' });
  assert.deepEqual(parseXUrl('https://fixupx.com/a/status/1234567890/video/1'), { id: '1234567890' });
  assert.deepEqual(parseIgUrl('https://instagr.am/p/AbCdE12'), { id: 'AbCdE12' });
  assert.deepEqual(parseIgUrl('https://www.instagram.com/share/reel/ShAbC123'), { short: 'https://www.instagram.com/share/reel/ShAbC123' });
  assert.equal(await expandIg('https://www.instagram.com/share/reel/ShAbC123', { base }), 'RealCode99');
  assert.equal(await expandIg('https://www.instagram.com/share/LoginX1', { base }), 'NextCode7');
  assert.deepEqual(parseFbUrl('https://www.facebook.com/share/p/1AbcDEF/'), { short: 'https://www.facebook.com/share/p/1AbcDEF/' });
});

test('API: link rút gọn tới trang chỉ bản máy tính hỗ trợ → desktop', async () => {
  const r = await worker.fetch(new Request('https://tvideoauto.tinsoftware.net/api/v1/resolve', { method: 'POST', body: JSON.stringify({ url: 'https://bit.ly/abc' }) }), { TVA_SHORT_BASE: base });
  assert.deepEqual(await r.json(), { ok: false, code: 'desktop' });
});

test('trang: dán link rút gọn cũng tự lấy thông tin', async () => {
  const h = await (await worker.fetch(new Request('https://tvideoauto.tinsoftware.net/'), {})).text();
  assert.match(h, /Link rút gọn/);
  assert.match(h, /bit\\\\.ly/);
});
