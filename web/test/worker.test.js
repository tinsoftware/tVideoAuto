// Kiểm thử bản web với máy chủ TikTok giả (không cần mạng): node --test test/
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import worker from '../src/worker.js';
import { parseTikTokUrl, fileName, allowedFileHost } from '../src/tiktok.js';
import { parseXUrl, xToken, allowedXFile } from '../src/x.js';

let srv, base;
const MP4 = Buffer.alloc(4096, 7);
const seen = [];

function page(item, status = 0) {
  const data = { __DEFAULT_SCOPE__: { 'webapp.video-detail': { statusCode: status, itemInfo: { itemStruct: item } } } };
  return `<html><body><script id="__UNIVERSAL_DATA_FOR_REHYDRATION__" type="application/json">${JSON.stringify(data)}</script></body></html>`;
}

before(async () => {
  srv = http.createServer((req, res) => {
    seen.push({ url: req.url, ua: req.headers['user-agent'], cookie: req.headers.cookie || '', referer: req.headers.referer || '' });
    const vid = (id, extra = {}) => ({
      id,
      desc: 'Video mẫu <b>#demo</b>',
      author: { uniqueId: 'kenh.mau', nickname: 'Kênh Mẫu' },
      video: { duration: 15, width: 720, height: 1280, cover: base + '/cover.jpg', downloadAddr: base + '/file/' + id + '.mp4', ...extra },
    });
    if (req.url === '/@i/video/7300000000000000001') {
      res.setHeader('Set-Cookie', ['tt_chain_token=abc; Path=/; HttpOnly', 'ttwid=xyz; Path=/']);
      return res.end(page(vid('7300000000000000001')));
    }
    if (req.url === '/@i/video/7300000000000000002') return res.end(page(vid('7300000000000000002', { downloadAddr: '' })));
    if (req.url === '/@i/video/7300000000000000003') return res.end(page({}, 10204));
    if (req.url === '/@i/video/7300000000000000004') return res.end(page(vid('7300000000000000004', { downloadAddr: 'https://evil.example.com/x.mp4' })));
    if (req.url === '/@i/video/7300000000000000005') return res.end('<html>captcha</html>');
    if (req.url === '/ZSabc123/') {
      res.statusCode = 301;
      res.setHeader('Location', 'https://www.tiktok.com/@kenh.mau/video/7300000000000000001?_r=1');
      return res.end();
    }
    if (req.url.startsWith('/tweet-result?')) {
      const q = new URL(req.url, base).searchParams;
      res.setHeader('Content-Type', 'application/json');
      if (q.get('token') !== xToken(q.get('id'))) {
        res.statusCode = 400;
        return res.end('{}');
      }
      const tw = (id, media) => JSON.stringify({ __typename: 'Tweet', id_str: id, text: 'Bài mẫu https://t.co/abc', user: { name: 'Tài khoản Mẫu', screen_name: 'taikhoanmau' }, mediaDetails: media });
      const v = (n, dur) => ({ type: 'video', media_url_https: base + '/xcover.jpg', video_info: { duration_millis: dur, variants: [
        { content_type: 'application/x-mpegURL', url: base + '/x.m3u8' },
        { content_type: 'video/mp4', bitrate: 256000, url: base + '/xfile/' + n + '-low.mp4' },
        { content_type: 'video/mp4', bitrate: 2176000, url: base + '/xfile/' + n + '-hd.mp4' }] } });
      if (q.get('id') === '1800000000000000001') return res.end(tw('1800000000000000001', [v('a', 12000)]));
      if (q.get('id') === '1800000000000000002') return res.end(tw('1800000000000000002', [v('a', 12000), { type: 'photo' }, v('b', 30500)]));
      if (q.get('id') === '1800000000000000003') return res.end(tw('1800000000000000003', [{ type: 'photo' }]));
      if (q.get('id') === '1800000000000000004') return res.end(JSON.stringify({ __typename: 'TweetTombstone' }));
      res.statusCode = 404;
      return res.end('{}');
    }
    if (req.url.startsWith('/xfile/')) {
      res.setHeader('Content-Type', 'video/mp4');
      return res.end(req.url.includes('-hd') ? MP4 : Buffer.alloc(10));
    }
    if (req.url.startsWith('/file/7300000000000000001.mp4')) {
      if (!String(req.headers.cookie).includes('tt_chain_token=abc')) {
        res.statusCode = 403;
        return res.end('no cookie');
      }
      res.setHeader('Content-Type', 'video/mp4');
      res.setHeader('Content-Length', MP4.length);
      return res.end(MP4);
    }
    res.statusCode = 404;
    res.end('nf');
  });
  await new Promise((r) => srv.listen(0, '127.0.0.1', r));
  base = 'http://127.0.0.1:' + srv.address().port;
});
after(() => srv.close());

const env = () => ({ TVA_TIKTOK_BASE: base, TVA_X_BASE: base });
const call = (path, init) => worker.fetch(new Request('https://tvideoauto.tinsoftware.net' + path, init), env());
const resolve = async (url) => (await call('/api/v1/resolve', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ url }) })).json();

test('nhận dạng link', () => {
  assert.equal(parseTikTokUrl('https://www.tiktok.com/@a/video/7300000000000000001?is_from_webapp=1').id, '7300000000000000001');
  assert.equal(parseTikTokUrl('https://m.tiktok.com/v/7300000000000000001.html').id, '7300000000000000001');
  assert.ok(parseTikTokUrl('https://vt.tiktok.com/ZSabc123/').short);
  assert.ok(parseTikTokUrl('https://www.tiktok.com/@a/photo/7300000000000000009').photo);
  assert.equal(parseTikTokUrl('https://www.youtube.com/watch?v=x'), null);
  assert.equal(parseTikTokUrl('https://tiktok.com.evil.com/@a/video/7300000000000000001'), null);
  assert.equal(parseTikTokUrl('javascript:alert(1)'), null);
});

test('lấy thông tin video', async () => {
  const j = await resolve('https://www.tiktok.com/@kenh.mau/video/7300000000000000001');
  assert.equal(j.ok, true);
  assert.equal(j.author, 'Kênh Mẫu');
  assert.equal(j.handle, 'kenh.mau');
  assert.equal(j.duration, 15);
  assert.equal(j.platform, 'tiktok');
  assert.equal(j.files.length, 1);
  assert.match(j.files[0].url, /^\/api\/v1\/file\?p=tiktok&id=7300000000000000001&i=0/);
  assert.match(seen.at(-1).ua, /tVideoAuto-web/);
});

test('link rút gọn vt.tiktok.com', async () => {
  const j = await resolve('https://vt.tiktok.com/ZSabc123/');
  assert.equal(j.ok, true);
  assert.equal(j.id, '7300000000000000001');
});

test('tải file kèm cookie phiên + tên file', async () => {
  const r = await call('/api/v1/file?p=tiktok&id=7300000000000000001&i=0');
  assert.equal(r.status, 200);
  assert.equal(r.headers.get('content-type'), 'video/mp4');
  assert.match(r.headers.get('content-disposition'), /attachment; filename="kenh\.mau - Video m_u <b> \[7300000000000000001\]\.mp4"|filename\*=UTF-8''/);
  const buf = Buffer.from(await r.arrayBuffer());
  assert.equal(buf.length, MP4.length);
  const last = seen.at(-1);
  assert.match(last.cookie, /tt_chain_token=abc/);
  assert.equal(last.referer, 'https://www.tiktok.com/');
});

test('các lỗi', async () => {
  assert.equal((await resolve('https://www.tiktok.com/@a/video/7300000000000000002')).code, 'nodownload');
  assert.equal((await resolve('https://www.tiktok.com/@a/video/7300000000000000003')).code, 'notfound');
  assert.equal((await resolve('https://www.tiktok.com/@a/video/7300000000000000005')).code, 'blocked');
  assert.equal((await resolve('https://www.tiktok.com/@a/photo/7300000000000000009')).code, 'photo');
  assert.equal((await resolve('https://www.youtube.com/watch?v=abc')).code, 'desktop');
  assert.equal((await resolve('xin chào')).code, 'badurl');
  assert.equal((await resolve('')).code, 'empty');
});

test('không tải file từ máy chủ lạ (SSRF)', async () => {
  const r = await call('/api/v1/file?p=tiktok&id=7300000000000000004');
  assert.equal(r.status, 502);
  assert.equal((await r.json()).code, 'blocked');
  // mở bằng trình duyệt (Accept: text/html) → quay về trang kèm mã lỗi, không tải về file JSON
  const h = await call('/api/v1/file?p=tiktok&id=7300000000000000004&l=en', { headers: { Accept: 'text/html,*/*' } });
  assert.equal(h.status, 302);
  assert.equal(h.headers.get('location'), 'https://tvideoauto.tinsoftware.net/en?e=blocked');
  assert.equal(allowedFileHost('https://v16-webapp-prime.tiktok.com/video/a.mp4'), true);
  assert.equal(allowedFileHost('https://v16-webapp.tiktokcdn.com/a.mp4'), true);
  assert.equal(allowedFileHost('https://tiktokcdn.com.evil.com/a.mp4'), false);
  assert.equal(allowedFileHost('http://v16.tiktokcdn.com/a.mp4'), false);
  assert.equal((await call('/api/v1/file?id=../../etc')).status, 400);
});

test('trang vi / en, chính sách, trạng thái', async () => {
  const vi = await call('/');
  assert.equal(vi.status, 200);
  const h = await vi.text();
  assert.match(h, /<html lang="vi">/);
  assert.match(h, /TẢI BẢN MÁY TÍNH/);
  assert.doesNotMatch(h, / download>/);
  assert.match(h, /tinsoftware\.net\/app\/tvideoauto/);
  assert.ok(vi.headers.get('content-security-policy'));
  const en = await (await call('/en')).text();
  assert.match(en, /<html lang="en">/);
  assert.match(en, /GET THE DESKTOP APP/);
  const pv = await call('/privacy');
  assert.equal(pv.status, 302);
  assert.equal(pv.headers.get('location'), 'https://tinsoftware.net/app/tvideoauto/privacy');
  assert.equal((await (await call('/api/v1/status')).json()).ok, true);
  assert.equal((await call('/api/v1/resolve')).status, 405);
});

test('X: nhận dạng link', () => {
  assert.equal(parseXUrl('https://x.com/taikhoanmau/status/1800000000000000001?s=20').id, '1800000000000000001');
  assert.equal(parseXUrl('https://mobile.twitter.com/a/status/1800000000000000001').id, '1800000000000000001');
  assert.ok(parseXUrl('https://x.com/taikhoanmau').other);
  assert.equal(parseXUrl('https://x.com.evil.com/a/status/1800000000000000001'), null);
  assert.equal(allowedXFile('https://video.twimg.com/ext_tw_video/1/pu/vid/a.mp4'), true);
  assert.equal(allowedXFile('https://video.twimg.com.evil.com/a.mp4'), false);
});

test('X: lấy thông tin + tải bản chất lượng cao nhất', async () => {
  const j = await resolve('https://x.com/taikhoanmau/status/1800000000000000001');
  assert.equal(j.ok, true);
  assert.equal(j.platform, 'x');
  assert.equal(j.title, 'Bài mẫu');
  assert.equal(j.handle, 'taikhoanmau');
  assert.equal(j.duration, 12);
  assert.equal(j.files.length, 1);
  const r = await call(j.files[0].url);
  assert.equal(r.status, 200);
  assert.equal(Buffer.from(await r.arrayBuffer()).length, MP4.length);
  assert.match(seen.at(-1).url, /-hd\.mp4$/);
});

test('X: bài nhiều video, lỗi', async () => {
  const j = await resolve('https://twitter.com/a/status/1800000000000000002');
  assert.equal(j.files.length, 2);
  assert.equal(j.files[1].duration, 30.5);
  assert.equal((await call(j.files[1].url)).status, 200);
  assert.match(seen.at(-1).url, /\/xfile\/b-hd\.mp4$/);
  assert.equal((await resolve('https://x.com/a/status/1800000000000000003')).code, 'novideo');
  assert.equal((await resolve('https://x.com/a/status/1800000000000000004')).code, 'private');
  assert.equal((await resolve('https://x.com/a/status/1800000000000000009')).code, 'notfound');
  assert.equal((await resolve('https://x.com/a')).code, 'badurl');
  assert.equal((await resolve('https://www.instagram.com/reel/abc/')).code, 'desktop');
});

test('tên file an toàn', () => {
  assert.equal(fileName({ id: '1', handle: 'a/b', title: 'x:y*z #tag' }), 'ab - x y z [1].mp4');
});
