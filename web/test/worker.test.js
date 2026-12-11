// Kiểm thử bản web với máy chủ TikTok giả (không cần mạng): node --test test/
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import worker from '../src/worker.js';
import { parseTikTokUrl, fileName, allowedFileHost } from '../src/tiktok.js';
import { parseXUrl, xToken, allowedXFile } from '../src/x.js';
import { parseFbUrl, findFbVideo, allowedFbFile } from '../src/fb.js';
import { parseYtUrl, allowedYtImage } from '../src/yt.js';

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
    // Facebook giả: trang có video chính + video gợi ý khác; link chia sẻ chuyển hướng
    if (req.url === '/watch/?v=1100000000000001') {
      const esc = (u) => JSON.stringify(u).slice(1, -1).replace(/\//g, '\\/');
      return res.end('<html><head><meta property="og:title" content="Video Facebook mẫu" /><meta property="og:image" content="' + base + '/fbcover.jpg?a=1&amp;b=2" /></head><body><script>' +
        '{"videoId":"1999999999999999","browser_native_hd_url":"' + esc(base + '/fbfile/other.mp4') + '"}' + 'x'.repeat(50000) +
        '{"videoId":"1100000000000001","playable_duration_in_ms":21500,"owner":{"__typename":"Page","name":"Trang M\\u1eabu"},"browser_native_sd_url":"' + esc(base + '/fbfile/sd.mp4?x=1&y=2') + '","browser_native_hd_url":"' + esc(base + '/fbfile/hd.mp4?x=1&y=2') + '"}' +
        '</script></body></html>');
    }
    if (req.url === '/watch/?v=1100000000000002') return res.end('<html><form id="login_form"></form></html>');
    if (req.url === '/watch/?v=1100000000000003') {
      res.statusCode = 302;
      res.setHeader('Location', base + '/login/?next=x');
      return res.end();
    }
    if (req.url.startsWith('/login/')) return res.end('<html>login</html>');
    if (req.url === '/share/v/AbCdEf123/') {
      res.statusCode = 302;
      res.setHeader('Location', 'https://www.facebook.com/reel/1100000000000001/?mibextid=abc');
      return res.end();
    }
    if (req.url.startsWith('/fbfile/')) {
      res.setHeader('Content-Type', 'video/mp4');
      return res.end(req.url.startsWith('/fbfile/hd.mp4?x=1&y=2') ? MP4 : Buffer.alloc(10));
    }
    // YouTube giả: oEmbed + ảnh bìa (video "noMaxres000" không có maxres)
    if (req.url.startsWith('/oembed?')) {
      const v = new URL(new URL(req.url, base).searchParams.get('url')).searchParams.get('v');
      res.setHeader('Content-Type', 'application/json');
      if (v === 'notFound000') {
        res.statusCode = 404;
        return res.end('Not Found');
      }
      return res.end(JSON.stringify({ title: 'Video YouTube mẫu', author_name: 'Kênh YouTube Mẫu' }));
    }
    if (req.url.startsWith('/vi/')) {
      if (req.url === '/vi/noMaxres000/maxresdefault.jpg') {
        res.statusCode = 404;
        return res.end('nf');
      }
      res.setHeader('Content-Type', 'image/jpeg');
      return res.end(Buffer.from(req.url));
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

const env = () => ({ TVA_TIKTOK_BASE: base, TVA_X_BASE: base, TVA_FB_BASE: base, TVA_YT_BASE: base, TVA_YTIMG_BASE: base });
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
  assert.equal((await resolve('https://www.threads.net/@a/post/abc')).code, 'desktop');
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

test('Facebook: nhận dạng link', () => {
  assert.equal(parseFbUrl('https://www.facebook.com/watch/?v=1100000000000001').id, '1100000000000001');
  assert.equal(parseFbUrl('https://m.facebook.com/watch?v=1100000000000001&ref=sharing').id, '1100000000000001');
  assert.equal(parseFbUrl('https://www.facebook.com/reel/1100000000000001/?s=1').id, '1100000000000001');
  assert.equal(parseFbUrl('https://www.facebook.com/trangmau/videos/ten-video/1100000000000001/').id, '1100000000000001');
  assert.equal(parseFbUrl('https://web.facebook.com/trangmau/videos/1100000000000001').id, '1100000000000001');
  assert.ok(parseFbUrl('https://fb.watch/AbC12xyZ/').short);
  assert.ok(parseFbUrl('https://www.facebook.com/share/v/AbCdEf123/').short);
  assert.ok(parseFbUrl('https://www.facebook.com/trangmau').other);
  assert.equal(parseFbUrl('https://facebook.com.evil.com/watch/?v=1100000000000001'), null);
  assert.equal(allowedFbFile('https://video.fsgn5-1.fna.fbcdn.net/v/t42/a.mp4?x=1'), true);
  assert.equal(allowedFbFile('https://fbcdn.net.evil.com/a.mp4'), false);
  assert.equal(allowedFbFile('http://video.xx.fbcdn.net/a.mp4'), false);
  assert.equal(findFbVideo('<meta property="og:video" content="https://video.xx.fbcdn.net/a.mp4?a=1&amp;b=2">', '1').url, 'https://video.xx.fbcdn.net/a.mp4?a=1&b=2');
});

test('Facebook: lấy đúng video (không lấy video gợi ý), ưu tiên HD', async () => {
  const j = await resolve('https://www.facebook.com/watch/?v=1100000000000001');
  assert.equal(j.ok, true, JSON.stringify(j));
  assert.equal(j.platform, 'fb');
  assert.equal(j.title, 'Video Facebook mẫu');
  assert.equal(j.author, 'Trang Mẫu');
  assert.equal(j.duration, 21.5);
  assert.equal(j.cover, base + '/fbcover.jpg?a=1&b=2');
  assert.equal(j.files[0].hd, true);
  const r = await call(j.files[0].url);
  assert.equal(r.status, 200);
  assert.equal(Buffer.from(await r.arrayBuffer()).length, MP4.length);
  assert.equal(seen.at(-1).url, '/fbfile/hd.mp4?x=1&y=2');
  assert.equal((await resolve('https://www.facebook.com/share/v/AbCdEf123/')).id, '1100000000000001');
});

test('Facebook: bắt đăng nhập → báo dùng bản máy tính', async () => {
  assert.equal((await resolve('https://www.facebook.com/watch/?v=1100000000000002')).code, 'fblogin');
  assert.equal((await resolve('https://www.facebook.com/reel/1100000000000003')).code, 'fblogin');
});

test('YouTube: ảnh bìa', async () => {
  assert.equal(parseYtUrl('https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=1').id, 'dQw4w9WgXcQ');
  assert.equal(parseYtUrl('https://youtu.be/dQw4w9WgXcQ?si=x').id, 'dQw4w9WgXcQ');
  assert.equal(parseYtUrl('https://www.youtube.com/shorts/dQw4w9WgXcQ').id, 'dQw4w9WgXcQ');
  assert.equal(parseYtUrl('https://m.youtube.com/live/dQw4w9WgXcQ').id, 'dQw4w9WgXcQ');
  assert.ok(parseYtUrl('https://www.youtube.com/@kenh').other);
  assert.equal(allowedYtImage('https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg'), true);
  assert.equal(allowedYtImage('https://i.ytimg.com.evil.com/vi/dQw4w9WgXcQ/maxresdefault.jpg'), false);
  const j = await resolve('https://youtu.be/sampleVid01');
  assert.equal(j.ok, true);
  assert.equal(j.platform, 'yt');
  assert.equal(j.title, 'Video YouTube mẫu');
  assert.equal(j.author, 'Kênh YouTube Mẫu');
  assert.equal(j.files[0].kind, 'image');
  const r = await call(j.files[0].url);
  assert.equal(r.status, 200);
  assert.equal(r.headers.get('content-type'), 'image/jpeg');
  assert.match(r.headers.get('content-disposition'), /\[sampleVid01\]\.jpg/);
  assert.equal(await r.text(), '/vi/sampleVid01/maxresdefault.jpg');
  const j2 = await resolve('https://www.youtube.com/shorts/noMaxres000');
  assert.equal(await (await call(j2.files[0].url)).text(), '/vi/noMaxres000/sddefault.jpg');
  assert.equal((await resolve('https://www.youtube.com/watch?v=notFound000')).code, 'notfound');
  assert.equal((await call('/api/v1/file?p=yt&id=../etc/pass')).status, 400);
});

test('tên file an toàn', () => {
  assert.equal(fileName({ id: '1', handle: 'a/b', title: 'x:y*z #tag' }), 'ab - x y z [1].mp4');
});
