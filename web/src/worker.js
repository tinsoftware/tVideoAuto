// tVideoAuto web – Cloudflare Worker (tvideoauto.tinsoftware.net). Chế độ A của docs/gd2-web.md: tải video công khai có sẵn MP4
// (TikTok, X, Facebook) + ảnh bìa YouTube,
// không lưu link / file. API: POST /api/v1/resolve {url, lang} · GET /api/v1/file?id=… · GET /api/v1/status.
// env.TVA_TIKTOK_BASE / TVA_X_BASE / TVA_FB_BASE / TVA_YT_BASE / TVA_YTIMG_BASE (chỉ khi kiểm thử): máy chủ giả. env.RL (tùy chọn): Rate Limiting binding.
import { probeMp4, fetchHops } from './probe.js';
import { isShortener, unshorten } from './short.js';
import { TvaError, UA, parseTikTokUrl, expandShort, fetchTikTok, allowedFileHost, fileName } from './tiktok.js';
import { parseXUrl, fetchX, allowedXFile } from './x.js';
import { parseFbUrl, expandFb, fetchFb, allowedFbFile } from './fb.js';
import { parseYtUrl, fetchYt, allowedYtImage, allowedYtFile } from './yt.js';
import { hostOk } from './more.js';
import { parseIgUrl, expandIg, fetchIg, parseThreadsUrl, expandThreads, fetchThreads, allowedMetaFile } from './meta.js';
import {
  parsePinUrl, expandPin, fetchPin, allowedPinFile, parseTgUrl, fetchTg, allowedTgFile,
  parseStreamableUrl, fetchStreamable, allowedStreamableFile, parseImgurUrl, fetchImgur, allowedImgurFile,
} from './more.js';
import { renderPage, INTRO_URL, SLUGS, sitemap, SITE } from './page.js';
import { renderHub, renderArticle, renderTopic } from './artpage.js';
import { articleBySlug, artPath, topicBySlug, topicPath } from './articles.js';
import { mcpRoute, McpRelay } from './mcp.js';
import { ytqRoute, YtQuota } from './ytq.js';
import { getBasic, getZones, cspWith, robotsTxt, sitemapWith, htmlWith, zonesWith } from './basic.js';

export const VERSION = '0.4.0';

// Bảng nền tảng: nhận link (parse) → { id } | { short } | { other } | { photo } | null; mở link rút gọn (expand);
// lấy thông tin + danh sách file (info); máy chủ file được phép (allowed – chống SSRF); mẫu id (id) cho /api/v1/file.
// Thêm nền tảng: thêm một mục ở đây + tên / trang riêng trong page.js (PLATS) + kiểm thử với máy chủ giả.
const NUM = /^\d{5,25}$/;
const P = {
  x: {
    parse: parseXUrl,
    info: (id, env, lang) => fetchX(id, { fetch: pageFetch, base: env.TVA_X_BASE, lang }),
    allowed: (u, env) => allowedXFile(u, env.TVA_X_BASE),
    img: (u, env) => hostOk(u, env.TVA_X_BASE, /^pbs\.twimg\.com$/i),
    id: NUM,
  },
  yt: {
    parse: parseYtUrl,
    info: (id, env, lang) => fetchYt(id, { fetch: pageFetch, base: env.TVA_YT_BASE, imgBase: env.TVA_YTIMG_BASE, lang }),
    allowed: (u, env) => allowedYtFile(u, env.TVA_YTV_BASE),
    img: (u, env) => allowedYtImage(u, env.TVA_YTIMG_BASE),
    id: /^[\w-]{11}$/,
  },
  fb: {
    parse: parseFbUrl,
    expand: (s, env) => expandFb(s, { fetch: pageFetch, base: env.TVA_FB_BASE }),
    info: (id, env, lang) => fetchFb(id, { fetch: pageFetch, base: env.TVA_FB_BASE, lang }),
    allowed: (u, env) => allowedFbFile(u, env.TVA_FB_BASE),
    id: NUM,
  },
  ig: { parse: parseIgUrl, expand: (s, env) => expandIg(s, { fetch: pageFetch, base: env.TVA_IG_BASE }), info: (id, env, lang) => fetchIg(id, { fetch: pageFetch, base: env.TVA_IG_BASE, lang }), allowed: (u, env) => allowedMetaFile(u, env.TVA_IG_BASE), id: /^[\w-]{5,40}$/ },
  th: {
    parse: parseThreadsUrl,
    expand: (s, env) => expandThreads(s, { fetch: pageFetch, base: env.TVA_TH_BASE }),
    info: (id, env, lang) => fetchThreads(id, { fetch: pageFetch, base: env.TVA_TH_BASE, lang }),
    allowed: (u, env) => allowedMetaFile(u, env.TVA_TH_BASE),
    id: /^[\w.]{1,40}~[\w-]{5,40}$/,
  },
  pin: {
    parse: parsePinUrl,
    expand: (s, env) => expandPin(s, { fetch: pageFetch, base: env.TVA_PIN_BASE }),
    info: (id, env) => fetchPin(id, { fetch: pageFetch, base: env.TVA_PIN_BASE }),
    allowed: (u, env) => allowedPinFile(u, env.TVA_PIN_BASE),
    id: NUM,
  },
  tg: { parse: parseTgUrl, info: (id, env) => fetchTg(id, { fetch: pageFetch, base: env.TVA_TG_BASE }), allowed: (u, env) => allowedTgFile(u, env.TVA_TG_BASE), id: /^[A-Za-z]\w{3,31}-\d{1,9}$/ },
  sa: { parse: parseStreamableUrl, info: (id, env) => fetchStreamable(id, { fetch: pageFetch, base: env.TVA_SA_BASE }), allowed: (u, env) => allowedStreamableFile(u, env.TVA_SA_BASE), id: /^[a-z0-9]{3,12}$/i },
  im: { parse: parseImgurUrl, info: (id, env) => fetchImgur(id, { fetch: pageFetch, base: env.TVA_IM_BASE }), allowed: (u, env) => allowedImgurFile(u, env.TVA_IM_BASE), id: /^[A-Za-z0-9]{5,10}$/ },
  tiktok: {
    parse: parseTikTokUrl,
    expand: (s, env) => expandShort(s, { fetch: pageFetch, base: env.TVA_TIKTOK_BASE }),
    info: async (id, env, lang) => {
      const i = await fetchTikTok(id, { fetch: pageFetch, base: env.TVA_TIKTOK_BASE, lang });
      i.files = [{ index: 0, url: i.download, duration: i.duration }];
      // nhạc nền của video (MP3 TikTok cung cấp sẵn) + ảnh bìa gốc
      if (i.music) i.files.push({ index: 1, kind: 'audio', ext: 'mp3', url: i.music, title: i.musicTitle });
      if (i.coverBig) i.files.push({ index: i.files.length, kind: 'image', url: i.coverBig });
      return i;
    },
    allowed: (u, env) => allowedFileHost(u, env.TVA_TIKTOK_BASE),
    id: NUM,
  },
};
export const PLATFORMS = Object.keys(P);

// đọc trang của nền tảng: hết giờ thì bỏ (Facebook thử tới 4 trang – không để người dùng chờ mãi); chỉ dùng cho trang / API nhỏ,
// không dùng cho luồng file lớn (/api/v1/file – hết giờ sẽ cắt ngang khi đang tải)
const PAGE_MS = 10000;
const pageFetch = (u, o = {}) => fetch(u, o.signal || typeof AbortSignal === 'undefined' || !AbortSignal.timeout ? o : { ...o, signal: AbortSignal.timeout(PAGE_MS) });

// tên file trong Content-Disposition: filename* theo RFC 5987 (encodeURIComponent để nguyên ' ( ) *)
const rfc5987 = (s) => encodeURIComponent(s).replace(/['()*]/g, (c) => '%' + c.charCodeAt(0).toString(16).toUpperCase());

// khoá kiểm file: /api/v1/file đọc lại trang – danh sách có thể khác lần resolve (YouTube không cho link, TikTok thiếu nhạc,
// Facebook trả trang khác) → không lấy nhầm file theo vị trí: phải cùng loại + đuôi (+ chất lượng nếu có)
const fileKey = (f) => (f.kind || 'video')[0] + '.' + (f.ext || (f.kind === 'image' ? 'jpg' : 'mp4')) + (f.q ? '.' + String(f.q).replace(/[^\w]+/g, '') : '');

const SEC = {
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'X-Frame-Options': 'DENY',
};
const CSP = "default-src 'self'; img-src 'self' https: data:; style-src 'self' 'unsafe-inline'; font-src 'self'; script-src 'self' 'unsafe-inline' 'wasm-unsafe-eval'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'";

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...SEC },
  });
}
const fail = (code, status = 200) => json({ ok: false, code }, status);

async function limited(env, req) {
  if (!env.RL || typeof env.RL.limit !== 'function') return false;
  const ip = req.headers.get('cf-connecting-ip') || 'x';
  try {
    const { success } = await env.RL.limit({ key: ip });
    return !success;
  } catch {
    return false;
  }
}

// link → { p, id }; nền tảng chỉ có ở bản máy tính → TvaError('desktop')
async function target(url, env) {
  // link rút gọn chung (bit.ly, t.co…) → link thật rồi nhận dạng như link dán trực tiếp
  if (isShortener(url)) {
    url = await unshorten(url, { fetch: pageFetch, base: env.TVA_SHORT_BASE });
    console.log('short →', new URL(url).hostname);
  }
  for (const [p, d] of Object.entries(P)) {
    const r = d.parse(url);
    if (!r) continue;
    if (r.photo) throw new TvaError('photo');
    if (r.id) return { p, id: r.id };
    if (r.short && d.expand) return { p, id: await d.expand(r.short, env) };
    throw new TvaError('badurl');
  }
  let u = null;
  try {
    u = new URL(String(url).trim());
  } catch {}
  throw new TvaError(u && /^https?:$/.test(u.protocol) ? 'desktop' : 'badurl');
}

// thông tin + danh sách file; tự thêm nút ảnh bìa nếu nền tảng có ảnh mà chưa có mục ảnh (vị trí file cố định cho /api/v1/file)
async function info(tg, env, lang) {
  const it = await P[tg.p].info(tg.id, env, lang);
  if (it.cover && !it.files.some((f) => f.kind === 'image')) it.files.push({ index: it.files.length, kind: 'image', url: it.cover });
  // part = video thứ mấy trong bài (các bản chất lượng của cùng video chung part, module đã xếp cao trước); không ghi thì mỗi file một video
  let n = 0;
  for (const f of it.files) if ((f.kind || 'video') === 'video' && f.part == null) f.part = n++;
  return it;
}

// nền tảng không ghi rõ độ phân giải (Facebook "hd"/"sd", Instagram, Threads, Telegram…): đọc phần đầu file để biết độ phân giải thật,
// chỉ ghi HD khi cạnh ngắn ≥ 720; không đo được thì bỏ nhãn (không đoán). Chỉ đổi nhãn / thứ tự hiển thị – f.index giữ nguyên cho /api/v1/file.
async function realQuality(p, it, env) {
  const vids = it.files.filter((f) => (f.kind || 'video') === 'video' && f.url && !/^\d{3,4}p$/.test(f.q || '') && P[p].allowed(f.url, env)).slice(0, 4);
  if (!vids.length || p === 'tiktok') return;
  await Promise.all(vids.map(async (f) => {
    const r = await probeMp4(f.url, { allowed: (u) => P[p].allowed(u, env) });
    if (r) {
      const h = Math.min(r.w, r.h);
      f.q = h + 'p';
      f.hd = h >= 720;
      f.h = h;
      if (r.size) f.size = r.size;
    } else if (/^(?:HD|SD)$/.test(f.q || '')) {
      f.q = '';
      f.hd = false;
    }
  }));
  console.log('quality', p, it.id, vids.map((f) => f.q || '?').join(','));
  // trong cùng một video: bản cao hơn lên trước
  it.files.sort((a, b) => ((a.kind || 'video') === 'video' && (b.kind || 'video') === 'video' && a.part === b.part ? (b.h || 0) - (a.h || 0) : 0));
}

async function resolve(req, env) {
  if (await limited(env, req)) return fail('busy', 429);
  if (Number(req.headers.get('content-length') || 0) > 8192) return fail('badurl', 413);
  let body;
  try {
    body = await req.json();
  } catch {
    return fail('badurl', 400);
  }
  const url = body && typeof body.url === 'string' ? body.url.slice(0, 2000) : '';
  if (!url.trim()) return fail('empty', 400);
  const lang = body.lang === 'en' ? 'en' : 'vi';
  try {
    const tg = await target(url, env);
    const it = await info(tg, env, lang);
    await realQuality(tg.p, it, env);
    return json({
      ok: true,
      platform: tg.p,
      id: it.id,
      title: it.title,
      author: it.author,
      handle: it.handle,
      cover: it.cover,
      duration: it.duration,
      note: it.note || '',
      // merge: bản chỉ có hình (DASH) – trang tải cả bản tiếng (mergeUrl) rồi ghép trên trình duyệt (public/merge.js)
      // hiển thị: video (từng part, cao trước) → âm thanh → ảnh; f.index giữ nguyên cho /api/v1/file
      files: [...it.files].sort((a, b) => {
        const k = (f) => ({ video: 0, audio: 1, image: 2 })[f.kind || 'video'] ?? 3;
        return k(a) - k(b) || (k(a) === 0 ? (a.part ?? 0) - (b.part ?? 0) || (b.h || 0) - (a.h || 0) : 0);
      }).map((f) => {
        const fu = (i) => '/api/v1/file?p=' + tg.p + '&id=' + encodeURIComponent(it.id) + '&i=' + i + '&k=' + encodeURIComponent(fileKey(it.files[i] || {})) + '&l=' + lang;
        const o = { kind: f.kind || 'video', ext: f.ext || (f.kind === 'image' ? 'jpg' : 'mp4'), q: f.q || '', hd: f.hd, part: f.part, size: f.size || 0, duration: f.duration, url: fu(f.index) };
        if (f.merge != null) o.mergeUrl = fu(f.merge);
        if (f.codec) o.codec = String(f.codec).slice(0, 40);   // trang kiểm máy có phát được không (AV1 – iPhone đời cũ không)
        return o;
      }),
    });
  } catch (e) {
    if (e instanceof TvaError) {
      console.log('resolve', e.code, String(e.message));
      return fail(e.code);
    }
    console.error('resolve', e);
    return fail('upstream');
  }
}

// tải lại thông tin (link file chỉ dùng được ngắn hạn, TikTok gắn cookie phiên) rồi chuyển thẳng file cho trình duyệt.
// Lỗi: trình duyệt mở link → quay về trang chính kèm ?e=<mã> (hiện thông báo), gọi API → JSON.
async function file(req, env, url) {
  const p = url.searchParams.get('p') || 'tiktok';
  const id = url.searchParams.get('id') || '';
  const idx = Math.max(0, parseInt(url.searchParams.get('i') || '0', 10) || 0);
  const lang = url.searchParams.get('l') === 'en' ? 'en' : 'vi';
  const bad = (code, status, detail) => {
    console.log('file', p, id, code, detail || '');
    if ((req.headers.get('accept') || '').includes('text/html')) return Response.redirect(url.origin + (lang === 'en' ? '/en' : '/') + '?e=' + code, 302);
    return fail(code, status);
  };
  if (!Object.hasOwn(P, p) || !P[p].id.test(id)) return bad('badurl', 400);
  if (await limited(env, req)) return bad('busy', 429);
  let it;
  try {
    it = await info({ p, id }, env, lang);
  } catch (e) {
    return bad(e instanceof TvaError ? e.code : 'upstream', 502, String(e && e.message));
  }
  const want = url.searchParams.get('k') || '';
  let f = it.files[idx];
  if (want && (!f || fileKey(f) !== want)) {
    // vị trí đổi: tìm đúng bản (cùng loại / đuôi / chất lượng), không có thì cùng loại + đuôi; vẫn không có → báo lỗi, không đưa file khác
    f = it.files.find((x) => fileKey(x) === want) || it.files.find((x) => fileKey(x).split('.').slice(0, 2).join('.') === want.split('.').slice(0, 2).join('.'));
    if (!f) return bad('upstream', 502, 'file changed ' + want);
  }
  if (!f) return bad('notfound', 404, 'index ' + idx);
  if (f.kind === 'image') return image(req, env, p, it, f, bad);
  const ok = P[p].allowed(f.url, env);
  if (!ok) return bad('blocked', 502, 'host ' + (() => { try { return new URL(f.url).hostname; } catch { return '?'; } })());
  const h = { 'User-Agent': UA };
  if (p === 'tiktok') {
    h.Referer = 'https://www.tiktok.com/';
    if (it.cookie) h.Cookie = it.cookie;
  }
  const range = req.headers.get('range');
  if (range) h.Range = range;
  let up;
  try {
    up = await fetchHops(fetch, f.url, { headers: h }, (u) => P[p].allowed(u, env));
  } catch (e) {
    return bad('upstream', 502, String(e && e.message));
  }
  if (!up) return bad('blocked', 502, 'redirect to other host');
  if (!up.ok && up.status !== 206) return bad('blocked', 502, 'file HTTP ' + up.status);
  const ct = up.headers.get('content-type') || '';
  const audio = f.kind === 'audio';
  if (ct && !(audio ? /^(audio\/|video\/mp4|application\/octet-stream|binary\/)/i : /^(video\/|application\/octet-stream|binary\/)/i).test(ct)) return bad('blocked', 502, 'type ' + ct);
  const ext = f.ext || 'mp4';
  // tên file: thêm số video khi bài nhiều video, thêm chất lượng khi có nhiều bản (VD 123-2-720p.mp4)
  const same = it.files.filter((x) => (x.kind || 'video') === (f.kind || 'video') && (x.ext || 'mp4') === ext);
  const parts = new Set(same.map((x) => x.part)).size;
  const tag = (!audio && parts > 1 ? '-' + (f.part + 1) : '') + (same.length > parts && f.q ? '-' + String(f.q).replace(/[^\w]+/g, '') : '');
  const name = fileName({ ...it, id: it.id + tag }, ext);
  const out = new Headers({
    'Content-Type': audio ? (ext === 'mp3' ? 'audio/mpeg' : ext === 'webm' ? 'audio/webm' : 'audio/mp4') : 'video/mp4',
    'Content-Disposition': "attachment; filename=\"" + name.replace(/[^\x20-\x7e]/g, '_').replace(/"/g, '') + "\"; filename*=UTF-8''" + rfc5987(name),
    'Cache-Control': 'no-store',
    ...SEC,
  });
  for (const k of ['content-length', 'content-range', 'accept-ranges']) {
    const v = up.headers.get(k);
    if (v) out.set(k, v);
  }
  return new Response(up.body, { status: up.status, headers: out });
}

// ảnh bìa: thử lần lượt các link (YouTube: maxres → sd → hq – ảnh không có thì trả 404); chỉ máy chủ ảnh của nền tảng
async function image(req, env, p, it, f, bad) {
  const okImg = P[p].img || P[p].allowed;
  for (const u of f.urls || [f.url]) {
    if (!okImg(u, env)) return bad('blocked', 502, 'image host ' + (() => { try { return new URL(u).hostname; } catch { return '?'; } })());
    let r;
    try {
      r = await fetch(u, { headers: { 'User-Agent': UA, ...(p === 'tiktok' ? { Referer: 'https://www.tiktok.com/' } : {}) } });
    } catch (e) {
      return bad('upstream', 502, String(e && e.message));
    }
    if (!r.ok) continue;
    const ct = r.headers.get('content-type') || '';
    if (!/^image\//i.test(ct)) continue;
    const ext = /png/i.test(ct) ? 'png' : /webp/i.test(ct) ? 'webp' : /heic/i.test(ct) ? 'heic' : 'jpg';
    const name = fileName(it, ext);
    const out = new Headers({
      'Content-Type': ct.split(';')[0],
      'Content-Disposition': "attachment; filename=\"" + name.replace(/[^\x20-\x7e]/g, '_').replace(/"/g, '') + "\"; filename*=UTF-8''" + rfc5987(name),
      'Cache-Control': 'no-store',
      ...SEC,
    });
    const len = r.headers.get('content-length');
    if (len) out.set('content-length', len);
    return new Response(r.body, { status: 200, headers: out });
  }
  return bad('notfound', 404, 'no image');
}

export default {
  async fetch(req, env = {}) {
    const url = new URL(req.url);
    const p = url.pathname.replace(/\/+$/, '') || '/';
    const yq = await ytqRoute(req, env, p);   // bộ đếm tải lên YouTube dùng chung giữa các máy
    if (yq) return yq;
    const mr = await mcpRoute(req, env, p);   // MCP từ xa (trợ lý AI → máy nhà)
    if (mr) return mr;
    if (p === '/api/v1/status') return json({ ok: true, version: VERSION, platforms: PLATFORMS });
    if (p === '/api/v1/resolve') return req.method === 'POST' ? resolve(req, env) : fail('method', 405);
    if (p === '/api/v1/file') return req.method === 'GET' || req.method === 'HEAD' ? file(req, env, url) : fail('method', 405);
    if (p.startsWith('/api/')) return fail('notfound', 404);
    // chính sách & điều khoản: dùng chung trang của tVideoAuto (đã khai với Google) – bản web có ghi chú riêng ở trang chính
    if (p === '/privacy' || p === '/terms') return Response.redirect(INTRO_URL + p, 302);
    // Quản trị (tVietCalendar › Quản trị › tVideoAuto › Thiết lập): ads.txt, robots, sơ đồ trang, SEO, mã chèn – basic.js
    if (p === '/sitemap.xml') return new Response(sitemapWith(sitemap(), await getBasic(env), SITE), { headers: { 'Content-Type': 'application/xml; charset=utf-8', 'Cache-Control': 'public, max-age=3600' } });
    if (p === '/robots.txt') return new Response(robotsTxt(await getBasic(env), SITE), { headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'public, max-age=300' } });
    if (p === '/ads.txt') {
      const ads = String((await getBasic(env)).adsTxt || '').trim();
      return ads ? new Response(ads + '\n', { headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'public, max-age=300' } }) : new Response('Not found', { status: 404 });
    }
    // đường dẫn cũ của bài viết (20/12/2026) → blog
    const old = /^(\/bai-viet|\/en\/guides)(\/[a-z0-9-]+)?\/?$/.exec(p);
    if (old) return Response.redirect(url.origin + (old[1] === '/bai-viet' ? '/blog' : '/en/blog') + (old[2] || '') + url.search, 301);
    // blog (TS-SKILL mục 5): /blog · /blog/<slug> · /blog/cat/<chuyên mục> (vi) – /en/blog · /en/blog/<slug> · /en/blog/cat/<category> (en);
    // /chuyen-muc/ · /category/ → 301 sang /cat/; slug của ngôn ngữ kia → 301 về đúng trang; slug lạ → 404
    const bm = /^(\/en)?\/blog(?:\/(cat|chuyen-muc|category))?(?:\/([a-z0-9-]+))?\/?$/.exec(p);
    if (bm) {
      if (req.method !== 'GET' && req.method !== 'HEAD') return new Response('Method not allowed', { status: 405 });
      const L = bm[1] ? 'en' : 'vi', oth = L === 'en' ? 'vi' : 'en';
      const nf = () => new Response('Not found', { status: 404, headers: { 'Content-Type': 'text/plain; charset=utf-8', ...SEC } });
      let h;
      if (bm[2]) {
        if (!bm[3]) return Response.redirect(url.origin + artPath(L), 301);
        if (bm[2] !== 'cat') { const c = topicBySlug(L, bm[3]) || topicBySlug(oth, bm[3]); return c ? Response.redirect(url.origin + topicPath(L, c), 301) : nf(); }
        const tp = topicBySlug(L, bm[3]);
        if (!tp) { const o = topicBySlug(oth, bm[3]); return o ? Response.redirect(url.origin + topicPath(L, o), 301) : nf(); }
        h = renderTopic(L, tp);
      } else if (bm[3]) {
        const a = articleBySlug(L, bm[3]);
        if (!a) { const o = articleBySlug(oth, bm[3]); return o ? Response.redirect(url.origin + artPath(L, o), 301) : nf(); }
        h = renderArticle(L, a);
      } else h = renderHub(L);
      const b = await getBasic(env), z = await getZones(env);
      return new Response(zonesWith(htmlWith(h, b, false), z), {
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'public, max-age=300', 'Content-Security-Policy': cspWith(CSP, b, z), ...SEC },
      });
    }
    // trang chính + trang riêng từng nền tảng (SEO): / · /en · /<nền tảng> · /en/<nền tảng>
    const m = /^(?:\/(en))?(?:\/([a-z-]+))?$/.exec(p === '/' ? '' : p);
    if (m && (!m[2] || SLUGS.includes(m[2]))) {
      if (req.method !== 'GET' && req.method !== 'HEAD') return new Response('Method not allowed', { status: 405 });
      const b = await getBasic(env), z = await getZones(env);
      return new Response(zonesWith(htmlWith(renderPage(m[1] ? 'en' : 'vi', m[2] || ''), b, !m[1] && !m[2]), z), {
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'public, max-age=300', 'Content-Security-Policy': cspWith(CSP, b, z), ...SEC },
      });
    }
    if (p.startsWith('/en/') && !p.startsWith('/en/fonts')) return Response.redirect(url.origin + '/en', 301);
    if (env.ASSETS) return env.ASSETS.fetch(req);
    return new Response('Not found', { status: 404 });
  },
};

// Durable Object của MCP từ xa phải xuất từ file chính
export { McpRelay, YtQuota };
