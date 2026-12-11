// Quản trị bản web (basic.js): máy chủ cấu hình giả thay tVietCalendar /api/site?id=tva
import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import worker from '../src/worker.js';
import { resetBasic, cspWith, codeHosts } from '../src/basic.js';

let srv, api, basic = {}, hits = 0, status = 200;
before(async () => {
  srv = http.createServer((req, res) => { hits++; res.writeHead(status, { 'content-type': 'application/json' }); res.end(JSON.stringify(status === 200 ? { basic } : { error: 'x' })); });
  await new Promise((r) => srv.listen(0, '127.0.0.1', r));
  api = `http://127.0.0.1:${srv.address().port}/api/site?id=tva`;
});
after(() => srv.close());
beforeEach(() => { resetBasic(); hits = 0; status = 200; });
const get = (path, env = { TVA_SITE_API: api }) => worker.fetch(new Request('https://tvideoauto.tinsoftware.net' + path, { headers: { accept: 'text/html' } }), env);

test('không cấu hình → trang, robots, ads.txt mặc định', async () => {
  basic = {};
  const r = await get('/');
  assert.equal(r.status, 200);
  assert.doesNotMatch(r.headers.get('content-security-policy'), /googlesyndication/);
  assert.equal((await get('/ads.txt')).status, 404);
  const rb = await (await get('/robots.txt')).text();
  assert.match(rb, /Disallow: \/api\//); assert.match(rb, /Sitemap: https:\/\/tvideoauto\.tinsoftware\.net\/sitemap\.xml/);
  // không có API (kiểm thử / chạy cục bộ không ASSETS) → không gọi mạng
  resetBasic(); hits = 0;
  assert.equal((await get('/', {})).status, 200); assert.equal(hits, 0);
});

test('ads.txt, mã chèn, SEO trang chủ, CSP mở host quảng cáo', async () => {
  basic = {
    adsTxt: 'google.com, pub-0000000000000000, DIRECT, f08c47fec0942fa0',
    seoTitle: 'Tiêu đề SEO <thử>', seoDesc: 'Mô tả SEO', keywords: 'tải video, tiktok',
    ogImage: '/og/tva.png',
    headCode: '<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-0"></script>',
    bodyCode: '<!--body-->', footCode: '<!--foot-->',
  };
  assert.equal(await (await get('/ads.txt')).text(), basic.adsTxt + '\n');
  const r = await get('/');
  const h = await r.text();
  assert.match(h, /<title>Tiêu đề SEO &lt;thử&gt;<\/title>/);
  assert.match(h, /<meta name="description" content="Mô tả SEO">/);
  assert.match(h, /<meta name="keywords" content="tải video, tiktok">/);
  assert.match(h, /og:image" content="https:\/\/tvietcalendar\.tinsoftware\.net\/og\/tva\.png"/);
  assert.match(h, /adsbygoogle\.js\?client=ca-pub-0"><\/script><\/head>/);
  assert.match(h, /<body[^>]*><!--body-->/);
  assert.match(h, /<!--foot--><\/body>/);
  const csp = r.headers.get('content-security-policy');
  assert.match(csp, /script-src 'unsafe-inline' https:\/\/pagead2\.googlesyndication\.com/);
  assert.match(csp, /frame-src [^;]*doubleclick/);
  // trang nền tảng: giữ tiêu đề riêng, vẫn có mã chèn
  const fb = await (await get('/facebook')).text();
  assert.doesNotMatch(fb, /Tiêu đề SEO/); assert.match(fb, /<!--foot--><\/body>/);
  // nhớ 60 s: các lần trên chỉ gọi API 1 lần
  assert.equal(hits, 1);
});

test('noindex, Disallow thêm, sơ đồ trang bỏ / thêm', async () => {
  basic = { robots: ['/en/imgur'], smOff: ['/imgur', '/en/imgur'], smAdd: ['/huong-dan'] };
  const rb = await (await get('/robots.txt')).text();
  assert.match(rb, /Disallow: \/api\/\nDisallow: \/en\/imgur\n/);
  const sm = await (await get('/sitemap.xml')).text();
  assert.doesNotMatch(sm, /<loc>[^<]*\/imgur<\/loc>/);
  assert.match(sm, /<loc>https:\/\/tvideoauto\.tinsoftware\.net\/tiktok<\/loc>/);
  assert.match(sm, /<loc>https:\/\/tvideoauto\.tinsoftware\.net\/huong-dan<\/loc>/);
  resetBasic(); basic = { noindex: true };
  assert.equal(await (await get('/robots.txt')).text(), 'User-agent: *\nDisallow: /\n');
  assert.doesNotMatch(await (await get('/sitemap.xml')).text(), /<url>/);
  assert.match(await (await get('/en')).text(), /<meta name="robots" content="noindex, nofollow">/);
});

test('API lỗi → trang vẫn chạy, không mã chèn', async () => {
  status = 500; basic = { footCode: '<!--x-->' };
  const r = await get('/');
  assert.equal(r.status, 200); assert.doesNotMatch(await r.text(), /<!--x-->/);
  assert.deepEqual(codeHosts('<img src="https://a.example.com/x.png">'), ['https://a.example.com']);
  assert.equal(cspWith("script-src 'self'", {}), "script-src 'self'");
});
