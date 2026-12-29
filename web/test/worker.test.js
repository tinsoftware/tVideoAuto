// Kiểm thử bản web với máy chủ TikTok giả (không cần mạng): node --test test/
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import worker from '../src/worker.js';
import { parseTikTokUrl, fileName, allowedFileHost } from '../src/tiktok.js';
import { parseXUrl, xToken, allowedXFile } from '../src/x.js';
import { parseFbUrl, findFbVideo, allowedFbFile } from '../src/fb.js';
import { parseYtUrl, allowedYtImage } from '../src/yt.js';
import { scanFb } from '../src/scan.js';
import { readFileSync } from 'node:fs';
import { parseIgUrl, parseThreadsUrl, allowedMetaFile, findIg, findThreads, noStamp } from '../src/meta.js';
import { parsePinUrl, parseTgUrl, parseStreamableUrl, parseImgurUrl, allowedTgFile, allowedPinFile } from '../src/more.js';
import { renderPage, sitemap, SLUGS } from '../src/page.js';
import { ARTICLES, TOPICS, artPath, articleById, topicPath } from '../src/articles.js';
import { ICONS } from '../src/icons.js';

let srv, base;
const MP4 = Buffer.alloc(4096, 7);
// MP4 giả có hộp tkhd (độ phân giải w×h) ở đầu – để đo độ phân giải thật (probe.js)
const withTkhd = (buf, w, h) => {
  const b = Buffer.from(buf);
  b.writeUInt32BE(92, 0);
  b.write('tkhd', 4, 'latin1');
  b.writeUInt32BE(w << 16, 84);
  b.writeUInt32BE(h << 16, 88);
  return b;
};
const FBRES = { 'hd.mp4': [1280, 720], 'sd.mp4': [640, 360], 'hd6.mp4': [480, 854], 'sd6.mp4': [360, 640] };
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
      music: { title: 'Nhạc mẫu', playUrl: base + '/music/' + id + '.mp3' },
      video: { duration: 15, width: 720, height: 1280, cover: base + '/cover.jpg', originCover: base + '/cover-big.jpg', downloadAddr: base + '/file/' + id + '.mp4', ...extra },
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
        { content_type: 'video/mp4', bitrate: 256000, url: base + '/xfile/vid/640x360/' + n + '-low.mp4' },
        { content_type: 'video/mp4', bitrate: 2176000, url: base + '/xfile/vid/1280x720/' + n + '-hd.mp4' }] } });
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
    if (req.url === '/watch/?v=1100000000000007') {
      // Full HD chỉ có ở DASH (hình riêng + tiếng riêng) – trang ghép trên trình duyệt
      const e = (u) => u.replace(/\//g, '\\/');
      const rep = (mt, w, h, bw, u) => '\\u003CRepresentation mimeType=\\"' + mt + '\\"' + (w ? ' width=\\"' + w + '\\" height=\\"' + h + '\\"' : '') + ' bandwidth=\\"' + bw + '\\">\\u003CBaseURL>' + e(u) + '\\u003C\\/BaseURL>\\u003C\\/Representation>';
      return res.end('<script>{"videoId":"1100000000000007","playable_duration_in_ms":6000,"browser_native_hd_url":"' + e(base + '/fbfile/hd7.mp4') + '","dash_manifest":"\\u003CMPD>' +
        rep('video/mp4', 1920, 1080, 4000000, base + '/fbfile/v1080.mp4?a=1&b=2') + rep('video/mp4', 1920, 1080, 2000000, base + '/fbfile/v1080lo.mp4') + rep('video/mp4', 1280, 720, 1500000, base + '/fbfile/v720.mp4') +
        rep('audio/mp4', 0, 0, 128000, base + '/fbfile/a7.mp4') + '\\u003C\\/MPD>"}</script>');
    }
    if (req.url === '/watch/?v=1100000000000006') return res.end('<script>{"__typename":"Video","id":"1100000000000006","videoId":"1100000000000006","title":{"text":"Live mẫu"},"x":"' + 'y'.repeat(30000) + '","videoDeliveryLegacyFields":{},"progressive_urls":[{"progressive_url":"' + base.replace(/\//g, '\\/') + '\\/fbfile\\/sd6.mp4","failure_reason":null,"metadata":{"quality":"SD"}},{"progressive_url":"' + base.replace(/\//g, '\\/') + '\\/fbfile\\/hd6.mp4","failure_reason":null,"metadata":{"quality":"HD"}}]}</script>');
    if (req.url === '/watch/?v=1100000000000004' || req.url === '/watch/?v=1100000000000005') return res.end('<html><meta property="og:title" content="Livestream cũ mẫu"><script>{"videoId":"' + req.url.slice(-16) + '"}</script></html>');
    if (req.url.startsWith('/plugins/video.php')) {
      if (req.url.includes('1100000000000008')) return res.end('<meta property="og:title" content="Reel nh&#xfa;ng m&#7851;u &#x1f631;"><script>{"hd_src":"' + String(base + '/fbfile/hd.mp4?x=8') + '"}</script>');
      if (req.url.includes('1100000000000004')) return res.end('<script>{"hd_src":"' + String(base + '/fbfile/hd.mp4?x=1&y=2') + '","sd_src":"' + String(base + '/fbfile/sd.mp4') + '"}</script>');
      return res.end('<html></html>');
    }
    if (req.url === '/share/JtygkKSW0') {
      res.writeHead(302, { location: '/@kenh.th/post/THvid0001?xmt=AQF' });
      return res.end();
    }
    if (req.url === '/share/ThOgPage1') return res.end('<html><head><meta property="og:url" content="https://www.threads.com/@kenh.th/post/THvid0001"></head></html>');
    if (req.url === '/share/v/AppLink01/') return res.end('<meta property="al:android:url" content="fb://video/?id=1100000000000001">');
    if (req.url === '/watch/?v=1100000000000008') {
      res.writeHead(302, { location: '/login/?next=' + encodeURIComponent('https://www.facebook.com/reel/1100000000000008/') });
      return res.end();
    }
    if (req.url.startsWith('/login/')) return res.end('<html><form id="login_form"></form></html>');
    if (req.url === '/watch/?v=1100000000000002') return res.end('<html><form id="login_form"></form></html>');
    if (req.url === '/watch/?v=1100000000000003') {
      res.statusCode = 302;
      res.setHeader('Location', base + '/login/?next=x');
      return res.end();
    }
    if (req.url.startsWith('/login/')) return res.end('<html>login</html>');
    if (req.url === '/share/v/LiveLogin1/') {
      res.statusCode = 302;
      res.setHeader('Location', 'https://www.facebook.com/login/?next=' + encodeURIComponent('https://www.facebook.com/ten.mau.123/videos/1100000000000001/'));
      return res.end();
    }
    if (req.url === '/share/v/OgPage01/') return res.end('<html><head><meta property="og:url" content="https://www.facebook.com/ten.mau.123/videos/1100000000000001/"></head></html>');
    if (req.url === '/share/v/AbCdEf123/') {
      res.statusCode = 302;
      res.setHeader('Location', 'https://www.facebook.com/reel/1100000000000001/?mibextid=abc');
      return res.end();
    }
    if (req.url.startsWith('/fbfile/')) {
      res.setHeader('Content-Type', 'video/mp4');
      const wh = FBRES[req.url.slice(8).split('?')[0]];
      const body = req.url.startsWith('/fbfile/hd.mp4?x=1&y=2') ? MP4 : Buffer.alloc(200);
      return res.end(wh ? withTkhd(body, wh[0], wh[1]) : body);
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
    // Instagram giả (trang nhúng, JSON thoát 2 lớp như trang thật)
    if (req.url === '/p/IGvid0001/embed/captioned/') {
      const ctx = JSON.stringify({ gql_data: { shortcode_media: { owner: { id: '1', username: 'kenh.ig' }, display_url: base + '/igcover.jpg', video_url: base + '/igfile/a.mp4?x=1&y=2', video_duration: 9.5, edge_media_to_caption: { edges: [{ node: { text: 'Reels mẫu' } }] } } } });
      return res.end('<html><script>window.__s={"contextJSON":' + JSON.stringify(ctx) + '}</script></html>');
    }
    if (req.url === '/p/IGphoto01/embed/captioned/') return res.end('<html><img class="EmbeddedMediaImage" src="' + base + '/x.jpg"></html>');
    if (req.url === '/p/IGpriv001/embed/captioned/') return res.end('<html><div>Embed unavailable</div></html>');
    if (req.url.startsWith('/igfile/') || req.url.startsWith('/thfile/') || req.url.startsWith('/pinfile/') || req.url.startsWith('/tgfile/') || req.url.startsWith('/safile/') || req.url.startsWith('/imfile/')) {
      res.setHeader('Content-Type', 'video/mp4');
      return res.end(MP4);
    }
    // Threads giả
    if (req.url === '/@kenh.th/post/THvid0001/embed') {
      return res.end('<html><div><span class="BodyTextContainer">Bài <b>Threads</b> mẫu</span></div><video poster="' + base + '/thc.jpg&amp;a=1"><source src="' + base + '/thfile/1.mp4?a=1&amp;b=2" type="video/mp4"></video><video><source src="' + base + '/thfile/2.mp4"></video></html>');
    }
    // Pinterest giả
    if (req.url === '/pin/880000000000000001/') {
      const v = { videos: { video_list: { V_HLSV4: { url: base + '/x.m3u8' }, V_720P: { url: 'https://v1.pinimg.com/videos/mc/720p/aa/bb/cc.mp4', duration: 14000 }, V_EXP4: { url: 'https://v1.pinimg.com/videos/mc/expMp4/aa/bb/cc.mp4' } } } };
      return res.end('<html><head><meta property="og:title" content="Pin mẫu | Pinterest"><meta property="og:image" content="' + base + '/pinc.jpg"></head><script>' + JSON.stringify(v) + '</script></html>');
    }
    if (req.url === '/AbCd123') {
      res.statusCode = 302;
      res.setHeader('Location', 'https://www.pinterest.com/pin/880000000000000001/sent/?invite_code=x');
      return res.end();
    }
    // Telegram giả
    if (req.url === '/kenhmau/42?embed=1&mode=tme') {
      return res.end('<div class="tgme_widget_message"><a class="tgme_widget_message_owner_name" href="#"><span dir="auto">Kênh Mẫu</span></a>' +
        '<i class="tgme_widget_message_video_thumb" style="background-image:url(\'' + base + '/tgc.jpg\')"></i><video src="' + base + '/tgfile/v.mp4" class="tgme_widget_message_video"></video>' +
        '<time class="message_video_duration js-message_video_duration">1:05</time><div class="tgme_widget_message_text js-message_text" dir="auto">Video <b>mẫu</b></div></div>');
    }
    if (req.url === '/kenhmau/43?embed=1&mode=tme') return res.end('<div class="tgme_widget_message_error">Post not found</div>');
    // Streamable giả
    if (req.url === '/videos/abc12') {
      res.setHeader('Content-Type', 'application/json');
      return res.end(JSON.stringify({ status: 2, title: 'Clip mẫu', thumbnail_url: '//cdn.example/t.jpg', files: { mp4: { url: base + '/safile/a.mp4', height: 1080, duration: 33.2 } } }));
    }
    if (req.url === '/videos/proc1') return res.end(JSON.stringify({ status: 1 }));
    // Imgur giả
    if (req.url === '/Abc1234.mp4') {
      res.setHeader('Content-Type', 'video/mp4');
      res.statusCode = req.headers.range ? 206 : 200;
      return res.end(MP4.subarray(0, 1));
    }
    if (req.url.startsWith('/music/')) {
      res.setHeader('Content-Type', 'audio/mpeg');
      return res.end(Buffer.alloc(300, 3));
    }
    if (/^\/(?:cover-big|igcover|xcover|fbcover|pinc|tgc|thc)\.jpg/.test(req.url)) {
      res.setHeader('Content-Type', 'image/jpeg');
      return res.end(Buffer.from('JPEG:' + req.url));
    }
    // YouTube giả: trang xem video có ytInitialPlayerResponse (định dạng có link trực tiếp + một định dạng chỉ có signatureCipher – phải bỏ qua)
    if (req.url.startsWith('/watch?v=sampleVid01')) {
      const pr = { playabilityStatus: { status: 'OK' }, videoDetails: { title: 'Video YouTube mẫu {có ngoặc}', author: 'Kênh YouTube Mẫu', lengthSeconds: '212' },
        streamingData: {
          formats: [{ itag: 18, mimeType: 'video/mp4; codecs="avc1"', height: 360, qualityLabel: '360p', url: base + '/ytv/18.mp4' }, { itag: 22, mimeType: 'video/mp4', height: 720, signatureCipher: 's=abc&url=x' }],
          adaptiveFormats: [{ itag: 137, mimeType: 'video/mp4', height: 1080, url: base + '/ytv/137.mp4' }, { itag: 140, mimeType: 'audio/mp4; codecs="mp4a.40.2"', bitrate: 130000, url: base + '/ytv/140.m4a' }, { itag: 251, mimeType: 'audio/webm', bitrate: 160000, url: base + '/ytv/251.webm' }] } };
      return res.end('<html><script>var ytInitialPlayerResponse = ' + JSON.stringify(pr) + ';var meta = {};</script></html>');
    }
    if (req.url.startsWith('/watch?v=noMaxres000')) {
      return res.end('<script>var ytInitialPlayerResponse = {"playabilityStatus":{"status":"LOGIN_REQUIRED","reason":"Sign in to confirm"},"videoDetails":{"title":"Bị chặn","author":"K","lengthSeconds":"10"}};</script>');
    }
    if (req.url.startsWith('/ytv/')) {
      res.setHeader('Content-Type', req.url.endsWith('.m4a') ? 'audio/mp4' : 'video/mp4');
      return res.end(Buffer.from('YT:' + req.url));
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

const env = () => ({ TVA_TIKTOK_BASE: base, TVA_X_BASE: base, TVA_FB_BASE: base, TVA_YT_BASE: base, TVA_YTIMG_BASE: base, TVA_IG_BASE: base, TVA_TH_BASE: base, TVA_PIN_BASE: base, TVA_TG_BASE: base, TVA_SA_BASE: base, TVA_IM_BASE: base, TVA_YTV_BASE: base });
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
  assert.deepEqual(j.files.map((f) => f.kind), ['video', 'audio', 'image']);
  assert.match(j.files[0].url, /^\/api\/v1\/file\?p=tiktok&id=7300000000000000001&i=0/);
  assert.equal(j.files[1].ext, 'mp3');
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
  assert.equal((await resolve('https://vimeo.com/123456')).code, 'desktop');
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
  assert.deepEqual(j.files.map((f) => f.kind + ':' + f.q + ':' + f.part), ['video:720p:0', 'video:360p:0', 'image::undefined']);
  const r = await call(j.files[0].url);
  assert.match(r.headers.get('content-disposition'), /-720p/);
  assert.equal(r.status, 200);
  assert.equal(Buffer.from(await r.arrayBuffer()).length, MP4.length);
  assert.match(seen.at(-1).url, /-hd\.mp4$/);
});

test('X: bài nhiều video, lỗi', async () => {
  const j = await resolve('https://twitter.com/a/status/1800000000000000002');
  assert.deepEqual(j.files.filter((f) => f.kind === 'video').map((f) => f.part + ':' + f.q), ['0:720p', '0:360p', '1:720p', '1:360p']);
  assert.equal(j.files[2].duration, 30.5);
  const r2 = await call(j.files[2].url);
  assert.equal(r2.status, 200);
  assert.match(r2.headers.get('content-disposition'), /2-720p/);
  assert.match(seen.at(-1).url, /\/xfile\/vid\/1280x720\/b-hd\.mp4$/);
  assert.equal((await resolve('https://x.com/a/status/1800000000000000003')).code, 'novideo');
  assert.equal((await resolve('https://x.com/a/status/1800000000000000004')).code, 'private');
  assert.equal((await resolve('https://x.com/a/status/1800000000000000009')).code, 'notfound');
  assert.equal((await resolve('https://x.com/a')).code, 'badurl');
  assert.equal((await resolve('https://www.dailymotion.com/video/x8abc')).code, 'desktop');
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
  assert.deepEqual(j.files.filter((f) => f.kind === 'video').map((f) => f.q + ':' + f.part), ['720p:0', '360p:0']);
  const r = await call(j.files[0].url);
  assert.equal(r.status, 200);
  assert.equal(Buffer.from(await r.arrayBuffer()).length, MP4.length);
  assert.equal(seen.at(-1).url, '/fbfile/hd.mp4?x=1&y=2');
  assert.equal((await resolve('https://www.facebook.com/share/v/AbCdEf123/')).id, '1100000000000001');
  // link Chia sẻ (video đã livestream…): chưa đăng nhập bị đưa sang /login/?next=<link video> → vẫn lấy được số video
  assert.equal((await resolve('https://www.facebook.com/share/v/LiveLogin1/')).id, '1100000000000001');
  assert.equal((await resolve('https://www.facebook.com/share/v/OgPage01/')).id, '1100000000000001');
  assert.equal((await resolve('https://www.facebook.com/share/v/AppLink01/')).id, '1100000000000001');
  // /watch không có link file → dự phòng khung nhúng công khai plugins/video.php; vẫn không có → fbnourl (không phải notfound)
  const e = await resolve('https://www.facebook.com/ten.mau.123/videos/1100000000000004/');
  assert.equal(e.ok, true, JSON.stringify(e));
  assert.deepEqual(e.files.filter((f) => f.kind === 'video').map((f) => f.q), ['720p', '360p']);
  assert.equal(e.title, 'Livestream cũ mẫu');
  assert.equal((await resolve('https://www.facebook.com/watch/?v=1100000000000005')).code, 'fbnourl');
  // kiểu mới progressive_urls, nằm xa chỗ khai báo id
  const g = await resolve('https://www.facebook.com/watch/?v=1100000000000006');
  assert.equal(g.ok, true, JSON.stringify(g));
  // khoá ghi "HD" nhưng file thật chỉ 480p → không ghi HD
  assert.deepEqual(g.files.filter((f) => f.kind === 'video').map((f) => f.q + ':' + !!f.hd), ['480p:false', '360p:false']);
  assert.equal(await (await call(g.files[0].url)).status, 200);
  assert.match(seen.at(-1).url, /hd6\.mp4$/);
  assert.equal(parseFbUrl('https://www.facebook.com/ten.mau.123/videos/1100000000000001').id, '1100000000000001');
});

test('Facebook: Full HD (DASH hình + tiếng riêng) → nút ghép trên trình duyệt (mergeUrl), không thêm bản ≤ 720p', async () => {
  const j = await resolve('https://www.facebook.com/watch/?v=1100000000000007');
  assert.equal(j.ok, true, JSON.stringify(j));
  const v = j.files.filter((f) => f.kind === 'video');
  assert.equal(v[0].q, '1080p');
  assert.ok(v[0].mergeUrl, JSON.stringify(v[0]));
  assert.equal(v.filter((f) => f.mergeUrl).length, 1, 'mỗi độ cao một bản (bitrate lớn nhất), bỏ 720p DASH');
  const a = j.files.find((f) => f.kind === 'audio');
  assert.equal(a.url, v[0].mergeUrl);
  // luồng hình qua /api/v1/file (cùng nguồn – trang tải bằng fetch rồi ghép)
  const r = await call(v[0].url);
  assert.equal(r.status, 200);
});

test('Facebook: trang xem chuyển sang đăng nhập (reel / máy chủ bị chặn) → vẫn lấy được qua khung nhúng công khai', async () => {
  const j = await resolve('https://www.facebook.com/reel/1100000000000008/');
  assert.equal(j.ok, true, JSON.stringify(j));
  assert.equal(j.title, 'Reel nhúng mẫu 😱');   // og:title mã số ký tự (&#x1ee5; / &#7851;) phải giải mã
  assert.ok(j.files.some((f) => f.kind === 'video'));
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
  assert.equal(j.title, 'Video YouTube mẫu {có ngoặc}');
  assert.equal(j.author, 'Kênh YouTube Mẫu');
  assert.equal(j.note, 'ythd');
  assert.equal(j.duration, 212);
  assert.deepEqual(j.files.map((f) => f.kind + ':' + f.q + ':' + f.ext), ['video:360p:mp4', 'audio:130 kbps:m4a', 'audio:160 kbps:webm', 'image::jpg']);
  assert.equal(await (await call(j.files[0].url)).text(), 'YT:/ytv/18.mp4');
  const a = await call(j.files[1].url);
  assert.equal(a.headers.get('content-type'), 'audio/mp4');
  assert.match(a.headers.get('content-disposition'), /\[sampleVid01\]\.m4a/);
  assert.equal(await a.text(), 'YT:/ytv/140.m4a');
  const w = await call(j.files[2].url);
  assert.equal(w.headers.get('content-type'), 'audio/webm');
  assert.equal(await w.text(), 'YT:/ytv/251.webm');
  const r = await call(j.files[3].url);
  assert.equal(r.status, 200);
  assert.equal(r.headers.get('content-type'), 'image/jpeg');
  assert.match(r.headers.get('content-disposition'), /\[sampleVid01\]\.jpg/);
  assert.equal(await r.text(), '/vi/sampleVid01/maxresdefault.jpg');
  const j2 = await resolve('https://www.youtube.com/shorts/noMaxres000');
  assert.equal(j2.note, 'ytnovid');
  assert.deepEqual(j2.files.map((f) => f.kind), ['image']);
  assert.equal(await (await call(j2.files[0].url)).text(), '/vi/noMaxres000/sddefault.jpg');
  assert.equal((await resolve('https://www.youtube.com/watch?v=notFound000')).code, 'notfound');
  assert.equal((await call('/api/v1/file?p=yt&id=../etc/pass')).status, 400);
});

test('Instagram: nhận dạng, trang nhúng, lỗi', async () => {
  assert.equal(parseIgUrl('https://www.instagram.com/reel/IGvid0001/?igsh=x').id, 'IGvid0001');
  assert.equal(parseIgUrl('https://instagram.com/kenh.ig/p/IGvid0001/').id, 'IGvid0001');
  assert.ok(parseIgUrl('https://www.instagram.com/kenh.ig/').other);
  assert.equal(parseIgUrl('https://instagram.com.evil.com/p/IGvid0001/'), null);
  assert.equal(allowedMetaFile('https://scontent-hkg4-1.cdninstagram.com/o1/v/t16/a.mp4'), true);
  assert.equal(allowedMetaFile('https://cdninstagram.com.evil.com/a.mp4'), false);
  const j = await resolve('https://www.instagram.com/reel/IGvid0001/');
  assert.equal(j.ok, true, JSON.stringify(j));
  assert.equal(j.platform, 'ig');
  assert.equal(j.title, 'Reels mẫu');
  assert.equal(j.handle, 'kenh.ig');
  assert.equal(j.duration, 9.5);
  assert.equal((await call(j.files[0].url)).status, 200);
  assert.equal(seen.at(-1).url, '/igfile/a.mp4?x=1&y=2');
  assert.equal((await resolve('https://www.instagram.com/p/IGphoto01/')).code, 'novideo');
  assert.equal((await resolve('https://www.instagram.com/p/IGpriv001/')).code, 'private');
  assert.equal(findIg('{"video_url":"https:\\/\\/a.cdninstagram.com\\/v.mp4?a=1\\u0026b=2"}').videos[0], 'https://a.cdninstagram.com/v.mp4?a=1&b=2');
});

test('Threads: video_versions = các bản kích thước của cùng video (cao trước)', () => {
  const v = findThreads('<script>{"video_versions":[{"type":102,"width":480,"height":854,"url":"https://a.cdninstagram.com/v/s.mp4"},{"type":101,"width":720,"height":1280,"url":"https://a.cdninstagram.com/v/h.mp4"}]}</script><video src="https://a.cdninstagram.com/v/h.mp4"></video>');
  assert.deepEqual(v.parts, [[{ url: 'https://a.cdninstagram.com/v/h.mp4', h: 720 }, { url: 'https://a.cdninstagram.com/v/s.mp4', h: 480 }]]);
});

test('Threads: trang nhúng, nhiều video', async () => {
  assert.equal(parseThreadsUrl('https://www.threads.net/@kenh.th/post/THvid0001?xmt=1').id, 'kenh.th~THvid0001');
  assert.equal(parseThreadsUrl('https://www.threads.com/@kenh.th/post/THvid0001').id, 'kenh.th~THvid0001');
  assert.ok(parseThreadsUrl('https://www.threads.net/@kenh.th').other);
  assert.ok(parseThreadsUrl('https://www.threads.com/share/JtygkKSW0').short);
  assert.equal(noStamp('Feliz Navidad 🥹08:34 · 24-12-2026'), 'Feliz Navidad 🥹');
  assert.equal(noStamp('Hello 8:34 PM · Dec 24, 2026'), 'Hello');
  assert.equal(noStamp('Giờ 08:34 vẫn giữ'), 'Giờ 08:34 vẫn giữ');
  assert.equal((await resolve('https://www.threads.com/share/JtygkKSW0')).id, 'kenh.th~THvid0001');
  assert.equal((await resolve('https://www.threads.com/share/ThOgPage1')).id, 'kenh.th~THvid0001');
  const j = await resolve('https://www.threads.net/@kenh.th/post/THvid0001');
  assert.equal(j.ok, true, JSON.stringify(j));
  assert.equal(j.title, 'Bài Threads mẫu');
  assert.equal(j.cover, base + '/thc.jpg&a=1');
  assert.equal(j.files.filter((f) => f.kind === 'video').length, 2);
  assert.match(j.files[0].url, /id=kenh\.th~THvid0001&i=0/);
  assert.equal((await call(j.files[0].url)).status, 200);
  assert.equal(seen.at(-1).url, '/thfile/1.mp4?a=1&b=2');
});

test('Pinterest, Telegram, Streamable, Imgur', async () => {
  assert.equal(parsePinUrl('https://www.pinterest.com/pin/880000000000000001/').id, '880000000000000001');
  assert.equal(parsePinUrl('https://pinterest.co.uk/pin/ten-pin--880000000000000001/').id, '880000000000000001');
  assert.ok(parsePinUrl('https://pin.it/AbCd123').short);
  assert.equal(allowedPinFile('https://v1.pinimg.com/videos/mc/720p/a.mp4'), true);
  const p = await resolve('https://www.pinterest.com/pin/880000000000000001/');
  assert.equal(p.ok, true, JSON.stringify(p));
  assert.equal(p.title, 'Pin mẫu');
  assert.equal(p.duration, 14);
  assert.deepEqual(p.files.filter((f) => f.kind === 'video').map((f) => f.q), ['720p', '']);
  assert.equal((await resolve('https://pin.it/AbCd123')).id, '880000000000000001');

  assert.equal(parseTgUrl('https://t.me/kenhmau/42').id, 'kenhmau-42');
  assert.equal(parseTgUrl('https://t.me/s/kenhmau/42').id, 'kenhmau-42');
  assert.ok(parseTgUrl('https://t.me/kenhmau').other);
  assert.equal(allowedTgFile('https://cdn4.cdn-telegram.org/file/a.mp4'), true);
  assert.equal(allowedTgFile('https://cdn-telegram.org.evil.com/a.mp4'), false);
  const g = await resolve('https://t.me/kenhmau/42');
  assert.equal(g.ok, true, JSON.stringify(g));
  assert.equal(g.author, 'Kênh Mẫu');
  assert.equal(g.title, 'Video mẫu');
  assert.equal(g.duration, 65);
  assert.equal(g.cover, base + '/tgc.jpg');
  assert.equal((await call(g.files[0].url)).status, 200);
  assert.equal((await resolve('https://t.me/kenhmau/43')).code, 'notfound');

  assert.equal(parseStreamableUrl('https://streamable.com/abc12').id, 'abc12');
  const s = await resolve('https://streamable.com/abc12');
  assert.equal(s.ok, true, JSON.stringify(s));
  assert.equal(s.files[0].hd, true);
  assert.equal(s.duration, 33.2);
  assert.equal((await call(s.files[0].url)).status, 200);
  assert.equal((await resolve('https://streamable.com/proc1')).code, 'notready');

  assert.equal(parseImgurUrl('https://i.imgur.com/Abc1234.gifv').id, 'Abc1234');
  assert.ok(parseImgurUrl('https://imgur.com/gallery/ten-album-Abc1234').other);
  const im = await resolve('https://imgur.com/Abc1234');
  assert.equal(im.ok, true, JSON.stringify(im));
  assert.equal((await resolve('https://imgur.com/Zzz9999')).code, 'notfound');
});

test('SEO: trang riêng từng nền tảng, sitemap, FAQ', async () => {
  for (const s of SLUGS) {
    const r = await call('/' + s);
    assert.equal(r.status, 200, s);
    const h = await r.text();
    assert.match(h, new RegExp('<link rel="canonical" href="https://tvideoauto\\.tinsoftware\\.net/' + s + '">'));
    assert.match(h, /"@type":"FAQPage"/);
    assert.equal((await call('/en/' + s)).status, 200);
  }
  const fb = await (await call('/facebook')).text();
  assert.match(fb, /<h1><span class="app"><b>t<\/b>VideoAuto<\/span> • Tải video Facebook<\/h1>/);
  assert.match(fb, /Cách lấy link Facebook\?/);
  const yt = await (await call('/en/youtube')).text();
  assert.match(yt, /VideoAuto<\/span> • Download YouTube videos<\/h1>/);
  assert.match(yt, /hreflang="vi" href="https:\/\/tvideoauto\.tinsoftware\.net\/youtube"/);
  const sm = await call('/sitemap.xml');
  assert.match(sm.headers.get('content-type'), /xml/);
  const x = await sm.text();
  assert.equal((x.match(/<url>/g) || []).length, (SLUGS.length + 1 + ARTICLES.length + 1 + TOPICS.length) * 2);
  for (const a of ARTICLES) assert.ok(x.includes('https://tvideoauto.tinsoftware.net' + artPath('en', a)), a.id);
  assert.equal(sitemap(), x);
  const home = renderPage('vi');
  for (const n of ['TikTok', 'Facebook', 'Instagram', 'Threads', 'Pinterest', 'Telegram']) assert.match(home, new RegExp('href="/' + n.toLowerCase() + '"'));
  assert.notEqual((await call('/khongco')).status, 200);
});

test('âm thanh TikTok, ảnh bìa mọi nền tảng', async () => {
  const j = await resolve('https://www.tiktok.com/@kenh.mau/video/7300000000000000001');
  const a = await call(j.files[1].url);
  assert.equal(a.status, 200);
  assert.equal(a.headers.get('content-type'), 'audio/mpeg');
  assert.match(a.headers.get('content-disposition'), /\.mp3"/);
  const c = await call(j.files[2].url);
  assert.equal(c.headers.get('content-type'), 'image/jpeg');
  assert.equal(await c.text(), 'JPEG:/cover-big.jpg');
  const ig = await resolve('https://www.instagram.com/reel/IGvid0001/');
  assert.equal(ig.files.at(-1).kind, 'image');
  assert.equal(await (await call(ig.files.at(-1).url)).text(), 'JPEG:/igcover.jpg');
  const fb = await resolve('https://www.facebook.com/watch/?v=1100000000000001');
  assert.equal(fb.files.at(-1).kind, 'image');
  assert.equal((await call(fb.files.at(-1).url)).status, 200);
});

test('tên file an toàn', () => {
  assert.equal(fileName({ id: '1', handle: 'a/b', title: 'x:y*z #tag' }), 'ab - x y z [1].mp4');
});

test('Facebook: tìm video trong mã nguồn trang dán vào (chạy trên trình duyệt)', async () => {
  const src = readFileSync(new URL('../../tests/fb-sample.html', import.meta.url), 'utf8');
  const v = scanFb(src);
  assert.deepEqual(v.map((x) => x.id + ':' + !!x.hd + ':' + !!x.sd), ['1000000000000001:true:true', '2000000000000002:true:true', '3000000000000003:false:false', '4000000000000004:false:true']);
  assert.equal(v[0].hd, 'https://video.example-cdn.test/v/post_hd.mp4?oh=00_AAA&oe=6750A1B2');
  assert.equal(v[0].title, 'Video bài đăng trong nhóm 🎬');
  assert.equal(v[1].title, '');
  assert.equal(v[1].dur, 12);
  // mã nguồn lấy từ thuộc tính HTML (&quot;) và trang chỉ có og:video
  assert.equal(scanFb('<div data-x="{&quot;videoId&quot;:&quot;5000000000000005&quot;,&quot;playable_url&quot;:&quot;https:\\/\\/v.fbcdn.net\\/a.mp4?x=1&amp;y=2&quot;}">')[0].sd, 'https://v.fbcdn.net/a.mp4?x=1&y=2');
  assert.equal(scanFb('<meta property="og:video" content="https://v.fbcdn.net/b.mp4?a=1&amp;b=2">')[0].sd, 'https://v.fbcdn.net/b.mp4?a=1&b=2');
  assert.deepEqual(scanFb('<html>không có video</html>'), []);
  const h = await (await call('/facebook')).text();
  assert.match(h, /id="private"/);
  assert.match(h, /function scanFb/);
  assert.doesNotMatch(await (await call('/tiktok')).text(), /id="private"/);
  for (const sc of [...h.matchAll(/<script>([\s\S]*?)<\/script>/g)]) new Function(sc[1]);
});

test('bài viết: đủ trường, slug không trùng, rel hợp lệ, độ dài tiêu đề / mô tả', () => {
  const ids = new Set(), slugs = { vi: new Set(), en: new Set() };
  for (const a of ARTICLES) {
    assert.ok(!ids.has(a.id), a.id); ids.add(a.id);
    assert.ok(TOPICS.some((t) => t.id === a.topic), a.id + ' topic');
    for (const r of a.rel || []) assert.ok(articleById(r) && r !== a.id, a.id + ' rel ' + r);
    for (const L of ['vi', 'en']) {
      const c = a[L];
      for (const k of ['slug', 'name', 'title', 'desc', 'lead', 'cta']) assert.ok(c[k], `${a.id}.${L}.${k}`);
      assert.match(c.slug, /^[a-z0-9]+(-[a-z0-9]+)*$/, c.slug);
      assert.ok(!slugs[L].has(c.slug), c.slug); slugs[L].add(c.slug);
      assert.ok(!SLUGS.includes(c.slug), c.slug + ' trùng trang nền tảng');
      assert.ok(c.desc.length <= 170, `${a.id}.${L}.desc ${c.desc.length}`);
      assert.ok(c.title.length <= 95, `${a.id}.${L}.title ${c.title.length}`);
      assert.ok(c.s.length >= 3 && c.faq.length >= 2, a.id + ' nội dung');
    }
    assert.equal(a.vi.s.length, a.en.s.length, a.id + ' số phần vi / en');
  }
  for (const t of TOPICS) assert.ok(ARTICLES.some((a) => a.topic === t.id), t.id);
  for (const n of [...TOPICS.map((t) => t.icon), ...ARTICLES.map((a) => a.icon)]) assert.ok(ICONS[n], 'thiếu biểu tượng ' + n);
});

test('blog: trang Blog, chuyên mục /blog/cat/, từng bài – canonical, hreflang cặp, JSON-LD, 404, 301 (ngôn ngữ kia, đường dẫn cũ)', async () => {
  for (const L of ['vi', 'en']) {
    const r = await call(artPath(L));
    assert.equal(r.status, 200);
    const h = await r.text();
    assert.match(h, new RegExp(`<html lang="${L}"`));
    assert.ok(h.includes(`<link rel="canonical" href="https://tvideoauto.tinsoftware.net${artPath(L)}">`));
    for (const a of ARTICLES) assert.ok(h.includes(`href="${artPath(L, a)}"`), a.id);
    const ld = JSON.parse(h.match(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/)[1]);
    assert.deepEqual(ld['@graph'].map((x) => x['@type']), ['Organization', 'CollectionPage', 'BreadcrumbList']);
    assert.doesNotMatch(h, /<!--z:/);
  }
  for (const a of ARTICLES) {
    for (const L of ['vi', 'en']) {
      const r = await call(artPath(L, a));
      assert.equal(r.status, 200, artPath(L, a));
      const h = await r.text();
      assert.ok(h.includes(`hreflang="vi" href="https://tvideoauto.tinsoftware.net${artPath('vi', a)}"`));
      assert.ok(h.includes(`hreflang="en" href="https://tvideoauto.tinsoftware.net${artPath('en', a)}"`));
      assert.ok(h.includes('<meta property="og:type" content="article">'));
      const ld = JSON.parse(h.match(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/)[1]);
      assert.deepEqual(ld['@graph'].map((x) => x['@type']), ['Organization', 'TechArticle', 'FAQPage', 'BreadcrumbList']);
      assert.equal(ld['@graph'][2].mainEntity.length, a[L].faq.length);
      assert.equal((h.match(/<section class="asec"/g) || []).length, a[L].s.length);
      assert.match(h, /class="rights"/);
    }
  }
  for (const tp of TOPICS) {
    for (const L of ['vi', 'en']) {
      const r = await call(topicPath(L, tp));
      assert.equal(r.status, 200, topicPath(L, tp));
      const h = await r.text();
      assert.ok(h.includes(`<link rel="canonical" href="https://tvideoauto.tinsoftware.net${topicPath(L, tp)}">`));
      for (const a of ARTICLES.filter((x) => x.topic === tp.id)) assert.ok(h.includes(`href="${artPath(L, a)}"`), a.id);
      const ld = JSON.parse(h.match(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/)[1]);
      assert.deepEqual(ld['@graph'].map((x) => x['@type']), ['Organization', 'CollectionPage', 'BreadcrumbList']);
    }
    const c = await call('/blog/chuyen-muc/' + tp.slug.vi);
    assert.equal(c.status, 301); assert.equal(c.headers.get('location'), 'https://tvideoauto.tinsoftware.net' + topicPath('vi', tp));
    const ce = await call('/en/blog/cat/' + tp.slug.vi);
    assert.equal(ce.status, 301); assert.equal(ce.headers.get('location'), 'https://tvideoauto.tinsoftware.net' + topicPath('en', tp));
  }
  assert.equal((await call('/blog/cat/khong-co')).status, 404);
  const a = ARTICLES[0];
  for (const [o, n] of [['/bai-viet', '/blog'], ['/bai-viet/' + a.vi.slug, artPath('vi', a)], ['/en/guides', '/en/blog'], ['/en/guides/' + a.en.slug, artPath('en', a)]]) {
    const r = await call(o);
    assert.equal(r.status, 301, o); assert.equal(r.headers.get('location'), 'https://tvideoauto.tinsoftware.net' + n);
  }
  const x = await call('/blog/' + a.en.slug);
  assert.equal(x.status, 301); assert.equal(x.headers.get('location'), 'https://tvideoauto.tinsoftware.net' + artPath('vi', a));
  assert.equal((await call('/blog/khong-co-bai-nay')).status, 404);
  assert.equal((await call('/en/blog/nope')).status, 404);
  assert.equal((await call('/blog', { method: 'POST' })).status, 405);
  const home = renderPage('vi');
  for (const a2 of ARTICLES) assert.ok(home.includes(`href="${artPath('vi', a2)}"`), 'trang chính liên kết ' + a2.id);
});

test('file: khoá lạ (constructor, __proto__) → 400, không lỗi 500', async () => {
  for (const p of ['constructor', '__proto__', 'toString']) {
    const r = await call('/api/v1/file?p=' + p + '&id=abc&i=0');
    assert.equal(r.status, 400, p);
  }
});
