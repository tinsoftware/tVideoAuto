// tVideoAuto web – Instagram (bài / Reels công khai) và Threads qua TRANG NHÚNG công khai (`/embed/` – cùng nguồn với khung
// nhúng bài trên các trang web). Không đăng nhập, không cookie: bài riêng tư / Story / bị giới hạn → báo dùng bản máy tính.
import { TvaError, UA } from './tiktok.js';

const IG_HOST = /^(?:www\.|m\.)?instagram\.com$/i;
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
  const m = /^\/(?:[\w.]+\/)?(?:p|reels?|tv)\/([\w-]{5,40})/.exec(u.pathname);
  return m ? { id: m[1] } : { other: true };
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
  const m = /^\/@([\w.]{1,40})\/post\/([\w-]{5,40})/.exec(u.pathname);
  return m ? { id: m[1] + '~' + m[2] } : { other: true };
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
const unhtml = (s) => String(s || '').replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&#0?39;|&#x27;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>');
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
  for (const m of s.matchAll(/"video_versions":\[\{[^\]]*?"url":"(https?:[^"]+)"/g)) urls.push(m[1]);
  const poster = /<video\b[^>]*?\sposter="(https?:[^"]+)"/i.exec(html);
  const img = /"image_versions2":\{"candidates":\[\{[^\]]*?"url":"(https?:[^"]+)"/.exec(s);
  const text = /<span class="BodyTextContainer">([\s\S]*?)<\/span>\s*<\/div>/.exec(html) || /"caption":\{[^{}]*?"text":"((?:[^"\\]|\\.)*)"/.exec(s);
  return { videos: [...new Set(urls)].filter((u) => !/\.(?:jpe?g|png|webp)(?:\?|$)/i.test(u)), cover: poster ? unhtml(poster[1]) : img ? img[1] : '', title: text ? strip(text[1]) : '' };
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
    files: v.videos.map((url, i) => ({ index: i, url, duration: 0 })),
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
