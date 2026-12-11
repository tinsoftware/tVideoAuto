// tVideoAuto web – Cloudflare Worker (tvideoauto.tinsoftware.net). Chế độ A của docs/gd2-web.md: tải TikTok công khai,
// không lưu link / file. API: POST /api/v1/resolve {url, lang} · GET /api/v1/file?id=… · GET /api/v1/status.
// env.TVA_TIKTOK_BASE (chỉ khi kiểm thử): thay https://www.tiktok.com bằng máy chủ giả. env.RL (tùy chọn): Rate Limiting binding.
import { renderPage, INTRO_URL } from './page.js';
import { TvaError, UA, parseTikTokUrl, expandShort, fetchTikTok, allowedFileHost, fileName } from './tiktok.js';

export const VERSION = '0.1.0';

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

async function idFromUrl(url, env) {
  const p = parseTikTokUrl(url);
  if (!p) {
    let u = null;
    try {
      u = new URL(String(url).trim());
    } catch {}
    throw new TvaError(u && /^https?:$/.test(u.protocol) ? 'desktop' : 'badurl');
  }
  if (p.photo) throw new TvaError('photo');
  if (p.id) return p.id;
  if (p.short) return expandShort(p.short, { base: env.TVA_TIKTOK_BASE });
  throw new TvaError('badurl');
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
  try {
    const id = await idFromUrl(url, env);
    const info = await fetchTikTok(id, { base: env.TVA_TIKTOK_BASE, lang: body.lang });
    return json({
      ok: true,
      platform: 'tiktok',
      id: info.id,
      title: info.title,
      author: info.author,
      handle: info.handle,
      cover: info.cover,
      duration: info.duration,
      width: info.width,
      height: info.height,
      file: '/api/v1/file?id=' + info.id,
    });
  } catch (e) {
    if (e instanceof TvaError) return fail(e.code);
    console.error('resolve', e);
    return fail('upstream');
  }
}

// tải lại thông tin (link TikTok chỉ dùng được ngắn hạn, gắn cookie phiên) rồi chuyển thẳng file cho trình duyệt
async function file(req, env, url) {
  const id = url.searchParams.get('id') || '';
  if (!/^\d{6,25}$/.test(id)) return fail('badurl', 400);
  if (await limited(env, req)) return fail('busy', 429);
  let info;
  try {
    info = await fetchTikTok(id, { base: env.TVA_TIKTOK_BASE });
  } catch (e) {
    return fail(e instanceof TvaError ? e.code : 'upstream', 502);
  }
  if (!allowedFileHost(info.download, env.TVA_TIKTOK_BASE)) return fail('blocked', 502);
  const h = { 'User-Agent': UA, Referer: 'https://www.tiktok.com/' };
  if (info.cookie) h.Cookie = info.cookie;
  const range = req.headers.get('range');
  if (range) h.Range = range;
  const up = await fetch(info.download, { headers: h, redirect: 'follow' });
  if (!up.ok && up.status !== 206) return fail('blocked', 502);
  const ct = up.headers.get('content-type') || '';
  if (ct && !/^(video\/|application\/octet-stream|binary\/)/i.test(ct)) return fail('blocked', 502);
  const name = fileName(info);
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

export default {
  async fetch(req, env = {}) {
    const url = new URL(req.url);
    const p = url.pathname.replace(/\/+$/, '') || '/';
    if (p === '/api/v1/status') return json({ ok: true, version: VERSION, platforms: ['tiktok'] });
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
