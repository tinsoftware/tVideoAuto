// tVideoAuto web – Cloudflare Worker (tvideoauto.tinsoftware.net). Chế độ A của docs/gd2-web.md: tải video công khai có sẵn MP4
// (TikTok, X, Facebook) + ảnh bìa YouTube,
// không lưu link / file. API: POST /api/v1/resolve {url, lang} · GET /api/v1/file?id=… · GET /api/v1/status.
// env.TVA_TIKTOK_BASE / TVA_X_BASE / TVA_FB_BASE / TVA_YT_BASE / TVA_YTIMG_BASE (chỉ khi kiểm thử): máy chủ giả. env.RL (tùy chọn): Rate Limiting binding.
import { renderPage, INTRO_URL } from './page.js';
import { TvaError, UA, parseTikTokUrl, expandShort, fetchTikTok, allowedFileHost, fileName } from './tiktok.js';
import { parseXUrl, fetchX, allowedXFile } from './x.js';
import { parseFbUrl, expandFb, fetchFb, allowedFbFile } from './fb.js';
import { parseYtUrl, fetchYt, allowedYtImage } from './yt.js';

export const VERSION = '0.3.0';
export const PLATFORMS = ['tiktok', 'x', 'fb', 'yt'];
const IDS = { tiktok: /^\d{5,25}$/, x: /^\d{5,25}$/, fb: /^\d{5,25}$/, yt: /^[\w-]{11}$/ };

const SEC = {
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'X-Frame-Options': 'DENY',
};
const CSP = "default-src 'self'; img-src 'self' https: data:; style-src 'self' 'unsafe-inline'; font-src 'self'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'";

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

// link → { p: 'tiktok' | 'x', id }; nền tảng chỉ có ở bản máy tính → TvaError('desktop')
async function target(url, env) {
  const x = parseXUrl(url);
  if (x) {
    if (x.id) return { p: 'x', id: x.id };
    throw new TvaError('badurl');
  }
  const y = parseYtUrl(url);
  if (y) {
    if (y.id) return { p: 'yt', id: y.id };
    throw new TvaError('badurl');
  }
  const fb = parseFbUrl(url);
  if (fb) {
    if (fb.id) return { p: 'fb', id: fb.id };
    if (fb.short) return { p: 'fb', id: await expandFb(fb.short, { base: env.TVA_FB_BASE }) };
    throw new TvaError('badurl');
  }
  const p = parseTikTokUrl(url);
  if (!p) {
    let u = null;
    try {
      u = new URL(String(url).trim());
    } catch {}
    throw new TvaError(u && /^https?:$/.test(u.protocol) ? 'desktop' : 'badurl');
  }
  if (p.photo) throw new TvaError('photo');
  if (p.id) return { p: 'tiktok', id: p.id };
  if (p.short) return { p: 'tiktok', id: await expandShort(p.short, { base: env.TVA_TIKTOK_BASE }) };
  throw new TvaError('badurl');
}

async function info(tg, env, lang) {
  if (tg.p === 'x') return fetchX(tg.id, { base: env.TVA_X_BASE, lang });
  if (tg.p === 'fb') return fetchFb(tg.id, { base: env.TVA_FB_BASE, lang });
  if (tg.p === 'yt') return fetchYt(tg.id, { base: env.TVA_YT_BASE, imgBase: env.TVA_YTIMG_BASE });
  const i = await fetchTikTok(tg.id, { base: env.TVA_TIKTOK_BASE, lang });
  i.files = [{ index: 0, url: i.download, cover: i.cover, duration: i.duration }];
  return i;
}

async function resolve(req, env) {
  if (await limited(env, req)) return fail('busy', 429);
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
    return json({
      ok: true,
      platform: tg.p,
      id: it.id,
      title: it.title,
      author: it.author,
      handle: it.handle,
      cover: it.cover,
      duration: it.duration,
      files: it.files.map((f) => ({ kind: f.kind || 'video', hd: f.hd, duration: f.duration, url: '/api/v1/file?p=' + tg.p + '&id=' + it.id + '&i=' + f.index + '&l=' + lang })),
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
  if (!PLATFORMS.includes(p) || !IDS[p].test(id)) return bad('badurl', 400);
  if (await limited(env, req)) return bad('busy', 429);
  let it;
  try {
    it = await info({ p, id }, env, lang);
  } catch (e) {
    return bad(e instanceof TvaError ? e.code : 'upstream', 502, String(e && e.message));
  }
  const f = it.files[idx] || it.files[0];
  if (f.kind === 'image') return image(req, env, it, f, bad);
  const ok =
    p === 'x' ? allowedXFile(f.url, env.TVA_X_BASE) : p === 'fb' ? allowedFbFile(f.url, env.TVA_FB_BASE) : allowedFileHost(f.url, env.TVA_TIKTOK_BASE);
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
    up = await fetch(f.url, { headers: h, redirect: 'follow' });
  } catch (e) {
    return bad('upstream', 502, String(e && e.message));
  }
  if (!up.ok && up.status !== 206) return bad('blocked', 502, 'file HTTP ' + up.status);
  const ct = up.headers.get('content-type') || '';
  if (ct && !/^(video\/|application\/octet-stream|binary\/)/i.test(ct)) return bad('blocked', 502, 'type ' + ct);
  const name = fileName({ ...it, id: it.id + (it.files.length > 1 ? '-' + (f.index + 1) : '') });
  const out = new Headers({
    'Content-Type': 'video/mp4',
    'Content-Disposition': "attachment; filename=\"" + name.replace(/[^\x20-\x7e]/g, '_').replace(/"/g, '') + "\"; filename*=UTF-8''" + encodeURIComponent(name),
    'Cache-Control': 'no-store',
    ...SEC,
  });
  for (const k of ['content-length', 'content-range', 'accept-ranges']) {
    const v = up.headers.get(k);
    if (v) out.set(k, v);
  }
  return new Response(up.body, { status: up.status, headers: out });
}

// ảnh bìa YouTube: thử lần lượt maxres → sd → hq (ảnh không có thì i.ytimg.com trả 404)
async function image(req, env, it, f, bad) {
  for (const u of f.urls) {
    if (!allowedYtImage(u, env.TVA_YTIMG_BASE)) return bad('blocked', 502, 'image host');
    let r;
    try {
      r = await fetch(u, { headers: { 'User-Agent': UA } });
    } catch (e) {
      return bad('upstream', 502, String(e && e.message));
    }
    if (!r.ok) continue;
    if (!/^image\//i.test(r.headers.get('content-type') || '')) continue;
    const name = fileName(it, 'jpg');
    const out = new Headers({
      'Content-Type': 'image/jpeg',
      'Content-Disposition': "attachment; filename=\"" + name.replace(/[^\x20-\x7e]/g, '_').replace(/"/g, '') + "\"; filename*=UTF-8''" + encodeURIComponent(name),
      'Cache-Control': 'no-store',
      ...SEC,
    });
    const len = r.headers.get('content-length');
    if (len) out.set('content-length', len);
    return new Response(r.body, { status: 200, headers: out });
  }
  return bad('notfound', 404, 'no thumbnail');
}

export default {
  async fetch(req, env = {}) {
    const url = new URL(req.url);
    const p = url.pathname.replace(/\/+$/, '') || '/';
    if (p === '/api/v1/status') return json({ ok: true, version: VERSION, platforms: PLATFORMS });
    if (p === '/api/v1/resolve') return req.method === 'POST' ? resolve(req, env) : fail('method', 405);
    if (p === '/api/v1/file') return req.method === 'GET' || req.method === 'HEAD' ? file(req, env, url) : fail('method', 405);
    if (p.startsWith('/api/')) return fail('notfound', 404);
    // chính sách & điều khoản: dùng chung trang của tVideoAuto (đã khai với Google) – bản web có ghi chú riêng ở trang chính
    if (p === '/privacy' || p === '/terms') return Response.redirect(INTRO_URL + p, 302);
    if (p === '/' || p === '/en') {
      if (req.method !== 'GET' && req.method !== 'HEAD') return new Response('Method not allowed', { status: 405 });
      return new Response(renderPage(p === '/en' ? 'en' : 'vi'), {
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'public, max-age=300', 'Content-Security-Policy': CSP, ...SEC },
      });
    }
    if (p.startsWith('/en/')) return Response.redirect(url.origin + '/en', 301);
    if (env.ASSETS) return env.ASSETS.fetch(req);
    return new Response('Not found', { status: 404 });
  },
};
