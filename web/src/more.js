// tVideoAuto web – các nền tảng có sẵn file MP4 công khai, không cần đăng nhập, không cần ghép / render:
// Pinterest (Pin video), Telegram (bài trong kênh công khai, trang nhúng ?embed=1), Streamable (API công khai), Imgur (i.imgur.com/<id>.mp4).
import { TvaError, UA } from './tiktok.js';
import { flat } from './meta.js';

const unhtml = (s) => String(s || '').replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&#0?39;|&#x27;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>');
const strip = (s) => unhtml(String(s || '').replace(/<br\s*\/?>/gi, ' ').replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim();
const meta = (html, p) => {
  const m = new RegExp('<meta\\s+(?:property|name)="(?:og:)?' + p + '"\\s+content="([^"]*)"', 'i').exec(html);
  return m ? unhtml(m[1]) : '';
};
const url = (raw) => {
  try {
    const u = new URL(String(raw).trim());
    return /^https?:$/.test(u.protocol) ? u : null;
  } catch {
    return null;
  }
};

async function get(f, href, opt = {}) {
  let r;
  try {
    r = await f(href, { redirect: opt.redirect || 'follow', headers: { 'User-Agent': UA, Accept: opt.accept || 'text/html,*/*', ...(opt.headers || {}) } });
  } catch (e) {
    throw new TvaError('upstream', String(e && e.message));
  }
  if (opt.raw) return r;
  if (r.status === 404) throw new TvaError('notfound');
  if (r.status === 429) throw new TvaError('busy');
  if (!r.ok) throw new TvaError('blocked', 'HTTP ' + r.status);
  return r;
}

export function hostOk(href, base, re) {
  let u;
  try {
    u = new URL(href);
  } catch {
    return false;
  }
  if (base && u.origin === new URL(base).origin) return true;
  return u.protocol === 'https:' && re.test(u.hostname);
}

/* ---------- Pinterest ---------- */
const PIN_HOST = /^(?:[a-z]{2,3}\.|www\.)?pinterest\.(?:com|[a-z]{2,3}|co\.[a-z]{2}|com\.[a-z]{2})$/i;
export function parsePinUrl(raw) {
  const u = url(raw);
  if (!u) return null;
  if (/^pin\.it$/i.test(u.hostname)) return /^\/[\w-]{4,}/.test(u.pathname) ? { short: 'https://pin.it' + u.pathname } : { other: true };
  if (!PIN_HOST.test(u.hostname)) return null;
  const m = /^\/pin\/(?:[\w-]*--)?(\d{5,25})/.exec(u.pathname);
  return m ? { id: m[1] } : { other: true };
}
export async function expandPin(shortUrl, opt = {}) {
  const f = opt.fetch || fetch;
  let cur = opt.base ? opt.base + new URL(shortUrl).pathname : shortUrl;
  for (let hop = 0; hop < 4; hop++) {
    const r = await get(f, cur, { redirect: 'manual', raw: true });
    const loc = r.headers.get('location');
    if (!loc) break;
    const n = new URL(loc, cur);
    const m = /\/pin\/(?:[\w-]*--)?(\d{5,25})/.exec(n.pathname);
    if (m) return m[1];
    cur = opt.base ? opt.base + n.pathname + n.search : n.href;
  }
  throw new TvaError('notfound', 'no pin id');
}
export function findPin(html) {
  const s = flat(html);
  const all = [...s.matchAll(/"url":"(https:\/\/v\d*\.pinimg\.com\/videos\/[^"]+?\.mp4)"/g)].map((m) => m[1]);
  const rank = (u) => (/\/(?:1080p|expMp4|720p)\//.test(u) ? (/1080p/.test(u) ? 3 : /720p/.test(u) ? 2 : 1) : 0);
  all.sort((a, b) => rank(b) - rank(a));
  const dur = /"duration":(\d+)/.exec(s);
  return { videos: [...new Set(all)], duration: dur ? Number(dur[1]) / 1000 : 0 };
}
export async function fetchPin(id, opt = {}) {
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://www.pinterest.com';
  const html = await (await get(f, base + '/pin/' + id + '/')).text();
  const v = findPin(html);
  if (!v.videos.length) throw new TvaError(/pinimg\.com/.test(html) ? 'novideo' : 'blocked', 'no mp4, ' + html.length + ' bytes');
  return {
    id,
    title: (meta(html, 'title') || meta(html, 'description')).replace(/\s*\|\s*Pinterest\s*$/i, '').slice(0, 300),
    author: '',
    handle: '',
    cover: meta(html, 'image'),
    duration: v.duration,
    files: [{ index: 0, url: v.videos[0], duration: v.duration }],
  };
}
export const allowedPinFile = (u, base) => hostOk(u, base, /(?:^|\.)pinimg\.com$/i);

/* ---------- Telegram (kênh công khai) ---------- */
export function parseTgUrl(raw) {
  const u = url(raw);
  if (!u || !/^(?:www\.)?(?:t\.me|telegram\.me|telegram\.dog)$/i.test(u.hostname)) return null;
  const m = /^\/(?:s\/)?([A-Za-z][\w]{3,31})\/(\d{1,9})\/?$/.exec(u.pathname);
  return m ? { id: m[1] + '-' + m[2] } : { other: true };
}
export function findTg(html) {
  const videos = [...html.matchAll(/<video\b[^>]*?\ssrc="(https?:[^"]+)"/gi)].map((m) => unhtml(m[1]));
  const thumb = /tgme_widget_message_video_thumb"[^>]*background-image:url\('([^']+)'\)/.exec(html);
  const text = /<div class="tgme_widget_message_text[^"]*"[^>]*>([\s\S]*?)<\/div>/.exec(html);
  const owner = /<a class="tgme_widget_message_owner_name"[^>]*>(?:<span[^>]*>)?([^<]+)/.exec(html);
  const durs = [...html.matchAll(/<time class="message_video_duration[^"]*"[^>]*>([\d:]+)<\/time>/g)].map((m) => m[1].split(':').reduce((a, x) => a * 60 + Number(x), 0));
  return {
    videos: [...new Set(videos)],
    durs,
    cover: thumb ? unhtml(thumb[1]) : '',
    title: text ? strip(text[1]) : '',
    author: owner ? strip(owner[1]) : '',
    big: /tgme_widget_message_video_wrap[^"]*"[\s\S]{0,400}?message_media_not_supported|Media is too big/i.test(html),
  };
}
export async function fetchTg(id, opt = {}) {
  const [ch, post] = String(id).split('-');
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://t.me';
  const html = await (await get(f, base + '/' + ch + '/' + post + '?embed=1&mode=tme')).text();
  if (/tgme_widget_message_error/.test(html)) throw new TvaError('notfound');
  const v = findTg(html);
  if (!v.videos.length) throw new TvaError(v.big ? 'toobig' : 'novideo', html.length + ' bytes');
  return {
    id: ch + '-' + post,
    title: v.title.slice(0, 300),
    author: v.author,
    handle: ch,
    cover: v.cover,
    duration: v.durs[0] || 0,
    files: v.videos.map((u, i) => ({ index: i, url: u, duration: v.durs[i] || 0 })),
  };
}
export const allowedTgFile = (u, base) => hostOk(u, base, /(?:^|\.)(?:cdn-telegram\.org|telesco\.pe|telegram-cdn\.org)$/i);

/* ---------- Streamable ---------- */
export function parseStreamableUrl(raw) {
  const u = url(raw);
  if (!u || !/^(?:www\.)?streamable\.com$/i.test(u.hostname)) return null;
  const m = /^\/(?:[eo]\/)?([a-z0-9]{3,12})\/?$/i.exec(u.pathname);
  return m ? { id: m[1] } : { other: true };
}
export async function fetchStreamable(id, opt = {}) {
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://api.streamable.com';
  const r = await get(f, base + '/videos/' + id, { accept: 'application/json' });
  let j;
  try {
    j = await r.json();
  } catch {
    throw new TvaError('blocked', 'bad json');
  }
  if (j.status !== 2) throw new TvaError('notready', 'status ' + j.status);
  const fl = (j.files && (j.files.mp4 || j.files['mp4-mobile'])) || null;
  if (!fl || !fl.url) throw new TvaError('novideo');
  const abs = (s) => (String(s).startsWith('//') ? 'https:' + s : String(s));
  return {
    id,
    title: String(j.title || '').slice(0, 300),
    author: '',
    handle: '',
    cover: j.thumbnail_url ? abs(j.thumbnail_url) : '',
    duration: Number(fl.duration) || 0,
    files: [{ index: 0, url: abs(fl.url), duration: Number(fl.duration) || 0, hd: (fl.height || 0) >= 720 }],
  };
}
export const allowedStreamableFile = (u, base) => hostOk(u, base, /(?:^|\.)streamable\.com$/i);

/* ---------- Imgur (một video / GIF động) ---------- */
export function parseImgurUrl(raw) {
  const u = url(raw);
  if (!u || !/^(?:www\.|i\.|m\.)?imgur\.com$/i.test(u.hostname)) return null;
  const m = /^\/([A-Za-z0-9]{5,10})(?:\.(?:mp4|gifv|gif|webm))?\/?$/.exec(u.pathname);
  return m ? { id: m[1] } : { other: true };
}
export async function fetchImgur(id, opt = {}) {
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://i.imgur.com';
  const href = base + '/' + id + '.mp4';
  const r = await get(f, href, { raw: true, headers: { Range: 'bytes=0-0' } });
  if (r.status === 404 || /removed\.png/.test(r.url || '')) throw new TvaError('notfound');
  if (r.status === 429) throw new TvaError('busy');
  if (!(r.ok || r.status === 206) || !/^video\//i.test(r.headers.get('content-type') || '')) throw new TvaError('novideo', 'HTTP ' + r.status);
  try {
    await r.body?.cancel();
  } catch {}
  return { id, title: 'Imgur ' + id, author: '', handle: '', cover: base + '/' + id + 'h.jpg', duration: 0, files: [{ index: 0, url: href, duration: 0 }] };
}
export const allowedImgurFile = (u, base) => hostOk(u, base, /^i\.imgur\.com$/i);
