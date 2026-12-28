// tVideoAuto web – Instagram (bài / Reels công khai) và Threads qua TRANG NHÚNG công khai (`/embed/` – cùng nguồn với khung
// nhúng bài trên các trang web). Không đăng nhập, không cookie: bài riêng tư / Story / bị giới hạn → báo dùng bản máy tính.
import { TvaError, UA } from './tiktok.js';

const IG_HOST = /^(?:www\.|m\.)?(?:instagram\.com|instagr\.am)$/i;
const TH_HOST = /^(?:www\.)?threads\.(?:net|com)$/i;
const META_CDN = /(?:^|\.)(?:cdninstagram\.com|fbcdn\.net)$/i;

/** Instagram: /p/<mã>, /reel/<mã>, /reels/<mã>, /tv/<mã> (có thể kèm /<tên>/ phía trước) */
export function parseIgUrl(raw) {
  let u;
  try {
    u = new URL(String(raw).trim());
  } catch {
    return null;
  }
  if (!/^https?:$/.test(u.protocol) || !IG_HOST.test(u.hostname)) return null;
  // nút Chia sẻ của app Instagram: /share/<mã>, /share/reel/<mã>, /share/p/<mã> → chuyển hướng sang /reel/<mã thật>/
  if (/^\/share\/(?:(?:reel|p|tv)\/)?[\w-]{5,40}/.test(u.pathname)) return { short: 'https://www.instagram.com' + u.pathname };
  const m = /^\/(?:[\w.]+\/)?(?:p|reels?|tv)\/([\w-]{5,40})/.exec(u.pathname);
  return m ? { id: m[1] } : { other: true };
}

/** link chia sẻ /share/… → mã bài (đọc chuyển hướng, chỉ trong instagram.com) */
export async function expandIg(shortUrl, opt = {}) {
  const f = opt.fetch || fetch;
  let cur = opt.base ? opt.base + new URL(shortUrl).pathname : shortUrl;
  for (let hop = 0; hop < 4; hop++) {
    const r = await f(cur, { redirect: 'manual', headers: { 'User-Agent': UA } });
    const loc = r.headers.get('location');
    if (!loc) break;
    const n = new URL(loc, cur);
    const m = /^\/(?:[\w.]+\/)?(?:p|reels?|tv)\/([\w-]{5,40})/.exec(n.pathname);
    if (m) return m[1];
    if (!opt.base && !IG_HOST.test(n.hostname)) break;
    if (/\/accounts\/login/.test(n.pathname)) {
      const nx = n.searchParams.get('next') || '';
      const k = /\/(?:p|reels?|tv)\/([\w-]{5,40})/.exec(nx);
      if (k) return k[1];
      break;
    }
    cur = opt.base ? opt.base + n.pathname + n.search : n.href;
  }
  throw new TvaError('notfound', 'ig share: no code');
}

/** Threads: /@tên/post/<mã> → id "tên~mã" (trang nhúng cần cả tên) */
export function parseThreadsUrl(raw) {
  let u;
  try {
    u = new URL(String(raw).trim());
  } catch {
    return null;
  }
  if (!/^https?:$/.test(u.protocol) || !TH_HOST.test(u.hostname)) return null;
  // nút Chia sẻ của app Threads: threads.com/share/<mã> → chuyển hướng sang /@tên/post/<mã>
  if (/^\/share\/[\w-]{5,40}\/?$/.test(u.pathname)) return { short: 'https://www.threads.com' + u.pathname };
  const m = /^\/@([\w.]{1,40})\/post\/([\w-]{5,40})/.exec(u.pathname);
  return m ? { id: m[1] + '~' + m[2] } : { other: true };
}

const TH_POST = /\/@([\w.]{1,40})\/post\/([\w-]{5,40})/;

/** link chia sẻ Threads /share/… → "tên~mã": đọc chuyển hướng (chỉ trong threads.com / .net); trang trả về thẳng thì đọc og:url / canonical */
export async function expandThreads(shortUrl, opt = {}) {
  const f = opt.fetch || fetch;
  let cur = opt.base ? opt.base + new URL(shortUrl).pathname : shortUrl;
  for (let hop = 0; hop < 4; hop++) {
    const r = await f(cur, { redirect: 'manual', headers: { 'User-Agent': UA } });
    const loc = r.headers.get('location');
    if (!loc) {
      if (r.status !== 200) break;
      const html = flat(await r.text());
      const k = /<meta[^>]+(?:property="og:url"|rel="canonical")[^>]*?(?:content|href)="([^"]+)"/i.exec(html) || /<link[^>]+rel="canonical"[^>]*?href="([^"]+)"/i.exec(html);
      const m = TH_POST.exec(k ? k[1] : '') || TH_POST.exec(html);
      if (m) return m[1] + '~' + m[2];
      break;
    }
    const n = new URL(loc, cur);
    const m = TH_POST.exec(n.pathname);
    if (m) return m[1] + '~' + m[2];
    if (!opt.base && !TH_HOST.test(n.hostname)) break;
    // bắt đăng nhập: bài nằm trong tham số next
    const nx = n.searchParams.get('next') || '';
    const k = TH_POST.exec(nx);
    if (k) return k[1] + '~' + k[2];
    cur = opt.base ? opt.base + n.pathname + n.search : n.href;
  }
  throw new TvaError('notfound', 'threads share: no post');
}

// gỡ các lớp thoát chuỗi JSON lồng nhau trong trang (\\\/ \/ \" &) để dò bằng biểu thức thường
export function flat(html) {
  let s = String(html);
  for (let i = 0; i < 3; i++) {
    s = s
      .replace(/\\+\//g, '/')
      .replace(/\\+"/g, '"')
      .replace(/\\+u0026/gi, '&')
      .replace(/\\+u003[cC]/g, '<')
      .replace(/\\+u003[eE]/g, '>')
      .replace(/\\+u0025/g, '%');
  }
  return s;
}
const unhtml = (s) => String(s || '').replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>')
  // mã số ký tự (Facebook ghi og:title kiểu c&#x1ea3;m x&#xfa;c = "cảm xúc", emoji &#x1f631;)
  .replace(/&#x([0-9a-f]{1,6});/gi, (_, h) => { const c = parseInt(h, 16); return c > 0 && c <= 0x10ffff ? String.fromCodePoint(c) : ''; })
  .replace(/&#(\d{1,7});/g, (_, d) => { const c = Number(d); return c > 0 && c <= 0x10ffff ? String.fromCodePoint(c) : ''; });
const strip = (s) => unhtml(String(s || '').replace(/<br\s*\/?>/gi, ' ').replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim();

async function getPage(f, url, lang) {
  let r;
  try {
    r = await f(url, { redirect: 'follow', headers: { 'User-Agent': UA, 'Accept-Language': lang === 'en' ? 'en-US,en;q=0.8' : 'vi-VN,vi;q=0.9,en;q=0.6' } });
  } catch (e) {
    throw new TvaError('upstream', String(e && e.message));
  }
  if (r.status === 404) throw new TvaError('notfound');
  if (r.status === 429) throw new TvaError('busy');
  if (r.url && /\/(?:accounts\/)?login/.test(new URL(r.url).pathname)) throw new TvaError('private', 'login redirect');
  if (!r.ok) throw new TvaError('blocked', 'HTTP ' + r.status);
  return r.text();
}

/** tìm video trong mã trang nhúng Instagram */
export function findIg(html) {
  const s = flat(html);
  const vids = [...s.matchAll(/"video_url":"(https?:[^"]+)"/g)].map((m) => m[1]);
  const uniq = [...new Set(vids)];
  const num = (re) => {
    const m = re.exec(s);
    return m ? Number(m[1]) : 0;
  };
  const str = (re) => {
    const m = re.exec(s);
    return m ? m[1] : '';
  };
  let title = str(/"edge_media_to_caption":\{"edges":\[\{"node":\{"text":"((?:[^"\\]|\\.)*)"/);
  if (!title) {
    const cap = /<div class="Caption">([\s\S]*?)<div class="CaptionComments/.exec(html);
    if (cap) title = strip(cap[1].replace(/<a class="CaptionUsername"[\s\S]*?<\/a>/, ''));
  }
  return {
    videos: uniq,
    title,
    handle: str(/"owner":\{[^{}]*?"username":"([\w.]+)"/) || strip(str(/<span class="UsernameText">([^<]+)</)),
    cover: str(/"display_url":"(https?:[^"]+)"/) || unhtml(str(/<img class="EmbeddedMediaImage"[^>]*src="([^"]+)"/)),
    duration: num(/"video_duration":([\d.]+)/),
    hasMedia: /"display_url"|EmbeddedMediaImage/.test(s),
  };
}

export async function fetchIg(code, opt = {}) {
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://www.instagram.com';
  const html = await getPage(f, base + '/p/' + code + '/embed/captioned/', opt.lang);
  const v = findIg(html);
  if (!v.videos.length) throw new TvaError(v.hasMedia ? 'novideo' : 'private', 'no video_url, ' + html.length + ' bytes');
  const files = v.videos.map((url, i) => ({ index: i, url, duration: i === 0 ? v.duration : 0 }));
  return { id: code, title: v.title.slice(0, 300), author: v.handle, handle: v.handle, cover: v.cover, duration: v.duration, files };
}

/** tìm video trong mã trang nhúng Threads */
export function findThreads(html) {
  const s = flat(html);
  const urls = [];
  for (const m of html.matchAll(/<(?:video|source)\b[^>]*?\ssrc="(https?:[^"]+)"/gi)) urls.push(unhtml(m[1]));
  // video_versions = các bản kích thước của CÙNG một video → một phần, cao trước
  const parts = [];
  for (const m of s.matchAll(/"video_versions":\[([^\]]*)\]/g)) {
    const vs = [...m[1].matchAll(/\{[^{}]*\}/g)].map((o) => {
      const u = /"url":"(https?:[^"]+)"/.exec(o[0]);
      const w = /"width":(\d+)/.exec(o[0]);
      const h = /"height":(\d+)/.exec(o[0]);
      return u ? { url: u[1], h: w && h ? Math.min(Number(w[1]), Number(h[1])) : 0 } : null;
    }).filter(Boolean).sort((a, b) => b.h - a.h);
    const uniq = vs.filter((v, i) => vs.findIndex((x) => x.url === v.url) === i);
    if (uniq.length && !parts.some((p) => p.some((x) => uniq.some((y) => y.url === x.url)))) parts.push(uniq);
  }
  const poster = /<video\b[^>]*?\sposter="(https?:[^"]+)"/i.exec(html);
  const img = /"image_versions2":\{"candidates":\[\{[^\]]*?"url":"(https?:[^"]+)"/.exec(s);
  const text = /<span class="BodyTextContainer">([\s\S]*?)<\/span>\s*<\/div>/.exec(html) || /"caption":\{[^{}]*?"text":"((?:[^"\\]|\\.)*)"/.exec(s);
  const isVid = (u) => !/\.(?:jpe?g|png|webp)(?:\?|$)/i.test(u);
  for (const u of [...new Set(urls)].filter(isVid)) if (!parts.some((p) => p.some((x) => x.url === u))) parts.push([{ url: u, h: 0 }]);
  return { parts, videos: parts.map((p) => p[0].url), cover: poster ? unhtml(poster[1]) : img ? img[1] : '', title: text ? noStamp(strip(text[1])) : '' };
}

/** bỏ giờ đăng trang nhúng dính cuối chữ ("… 08:34 · 24-12-2026", "… 8:34 PM · Dec 24, 2026") */
export function noStamp(t) {
  return String(t).replace(/\s*\d{1,2}:\d{2}(?:\s*[AP]M)?\s*·\s*(?:\d{1,4}[-/.]\d{1,2}[-/.]\d{1,4}|[A-Z][a-z]{2,8}\.? \d{1,2}, \d{4})\s*$/i, '').trim();
}

export async function fetchThreads(id, opt = {}) {
  const [user, code] = String(id).split('~');
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://www.threads.net';
  const html = await getPage(f, base + '/@' + user + '/post/' + code + '/embed', opt.lang);
  const v = findThreads(html);
  if (!v.videos.length) throw new TvaError(/<img|image_versions2/.test(html) ? 'novideo' : 'private', 'no video, ' + html.length + ' bytes');
  return {
    id: user + '~' + code,
    title: v.title.slice(0, 300),
    author: user,
    handle: user,
    cover: v.cover,
    duration: 0,
    files: v.parts.flatMap((p, part) => p.map((x) => ({ url: x.url, part, q: x.h ? x.h + 'p' : '', hd: x.h >= 720, duration: 0 }))).map((x, index) => ({ index, ...x })),
  };
}

/** file chỉ lấy từ CDN của Meta (*.cdninstagram.com, *.fbcdn.net, https) */
export function allowedMetaFile(url, base) {
  let u;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  if (base && u.origin === new URL(base).origin) return true;
  return u.protocol === 'https:' && META_CDN.test(u.hostname);
}
