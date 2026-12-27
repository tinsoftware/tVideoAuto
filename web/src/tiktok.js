// tVideoAuto web – lấy thông tin & file video TikTok từ trang video công khai (khối JSON __UNIVERSAL_DATA_FOR_REHYDRATION__,
// cách yt-dlp đang làm). Chỉ dùng link tải xuống chính thức của TikTok (downloadAddr – giữ watermark như nút Tải của
// TikTok); tác giả tắt tải xuống thì từ chối. Không đăng nhập, không vượt riêng tư.

export class TvaError extends Error {
  constructor(code, detail = '') {
    super(code + (detail ? ': ' + detail : ''));
    this.code = code;
  }
}

// gọi ra ngoài với tên thật của app (không giả trình duyệt)
export const UA = 'Mozilla/5.0 (compatible; tVideoAuto-web/1.0; +https://tinsoftware.net/app/tvideoauto)';

const TT_HOST = /^(?:www\.|m\.)?tiktok\.com$/i;
const TT_SHORT = /^(?:vt|vm)\.tiktok\.com$/i;
// máy chủ file video của TikTok (chống SSRF: không tải từ địa chỉ khác)
const TT_CDN = /(?:^|\.)(?:tiktok\.com|tiktokcdn\.com|tiktokcdn-us\.com|tiktokcdn-eu\.com|tiktokv\.com|tiktokv\.us|tiktokv\.eu|ibyteimg\.com|byteoversea\.com|muscdn\.com)$/i;

/** link người dùng dán → { id } (video), { short } (link rút gọn vt./vm.), null nếu không phải TikTok */
export function parseTikTokUrl(raw) {
  let u;
  try {
    u = new URL(String(raw).trim());
  } catch {
    return null;
  }
  if (u.protocol !== 'https:' && u.protocol !== 'http:') return null;
  if (TT_SHORT.test(u.hostname)) return { short: 'https://' + u.hostname.toLowerCase() + u.pathname };
  if (!TT_HOST.test(u.hostname)) return null;
  // link chia sẻ dạng www.tiktok.com/t/<mã>/
  if (/^\/t\/[\w-]{4,}/.test(u.pathname)) return { short: 'https://www.tiktok.com' + u.pathname };
  const m = /\/(?:video|photo)\/(\d{6,25})/.exec(u.pathname) || /^\/v\/(\d{6,25})/.exec(u.pathname);
  return m ? { id: m[1], photo: u.pathname.includes('/photo/') } : { other: true };
}

function cookiesOf(resp) {
  const list = typeof resp.headers.getSetCookie === 'function' ? resp.headers.getSetCookie() : [];
  return list.map((c) => c.split(';')[0].trim()).filter((c) => /^[\w.-]+=/.test(c)).join('; ');
}

/** link rút gọn vt.tiktok.com/… → mã video (đọc chuyển hướng, không theo sang nơi khác) */
export async function expandShort(shortUrl, opt = {}) {
  const f = opt.fetch || fetch;
  let url = opt.base ? opt.base + new URL(shortUrl).pathname : shortUrl;
  for (let i = 0; i < 3; i++) {
    const r = await f(url, { redirect: 'manual', headers: { 'User-Agent': UA } });
    const loc = r.headers.get('location');
    if (!loc) break;
    const next = new URL(loc, url);
    const p = parseTikTokUrl(next.href.replace(/^https?:\/\/[^/]+/, 'https://www.tiktok.com'));
    if (p && p.id) return p.id;
    if (!opt.base && !TT_HOST.test(next.hostname) && !TT_SHORT.test(next.hostname)) break;
    url = next.href;
  }
  throw new TvaError('notfound', 'short link');
}

/** đọc trang video → thông tin + link tải chính thức */
export async function fetchTikTok(id, opt = {}) {
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://www.tiktok.com';
  let r;
  try {
    r = await f(base + '/@i/video/' + id, {
      headers: { 'User-Agent': UA, 'Accept-Language': opt.lang === 'en' ? 'en' : 'vi,en;q=0.8', Accept: 'text/html' },
    });
  } catch (e) {
    throw new TvaError('upstream', String(e && e.message));
  }
  if (r.status === 404) throw new TvaError('notfound');
  if (r.status === 429) throw new TvaError('busy');
  if (!r.ok) throw new TvaError('blocked', 'HTTP ' + r.status);
  const html = await r.text();
  const m = /<script[^>]+id="__UNIVERSAL_DATA_FOR_REHYDRATION__"[^>]*>([\s\S]*?)<\/script>/.exec(html);
  if (!m) throw new TvaError('blocked', 'no data');
  let data;
  try {
    data = JSON.parse(m[1]);
  } catch {
    throw new TvaError('blocked', 'bad json');
  }
  const det = data && data.__DEFAULT_SCOPE__ && data.__DEFAULT_SCOPE__['webapp.video-detail'];
  if (!det) throw new TvaError('blocked', 'no detail');
  if (det.statusCode && det.statusCode !== 0) throw new TvaError(det.statusCode === 10204 ? 'notfound' : 'private', String(det.statusCode));
  const it = det.itemInfo && det.itemInfo.itemStruct;
  if (!it || !it.video) throw new TvaError('notfound');
  if (it.imagePost) throw new TvaError('photo');
  const v = it.video;
  const dl = v.downloadAddr || '';
  // video gắn giỏ hàng TikTok Shop / quảng cáo: TikTok để trống link video cho trang công khai (chỉ trình phát có chữ ký riêng phát được)
  if (!dl && (it.isECVideo || it.isAd)) throw new TvaError('tkshop');
  if (it.isAd) throw new TvaError('notfound', 'ad');
  if (!dl) throw new TvaError('nodownload');
  return {
    id: String(it.id || id),
    title: String(it.desc || '').slice(0, 300),
    author: (it.author && (it.author.nickname || it.author.uniqueId)) || '',
    handle: (it.author && it.author.uniqueId) || '',
    cover: v.cover || v.originCover || '',
    coverBig: v.originCover || v.cover || '',
    music: (it.music && it.music.playUrl) || '',
    musicTitle: (it.music && it.music.title) || '',
    duration: Number(v.duration) || 0,
    width: Number(v.width) || 0,
    height: Number(v.height) || 0,
    download: dl,
    cookie: cookiesOf(r),
  };
}

/** máy chủ file có thuộc TikTok không (base dùng khi kiểm thử máy chủ giả) */
export function allowedFileHost(url, base) {
  let u;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  if (base && u.origin === new URL(base).origin) return true;
  return u.protocol === 'https:' && TT_CDN.test(u.hostname);
}

/** tên file an toàn: "<tác giả> - <tiêu đề ngắn> [id].mp4" */
export function fileName(info, ext = 'mp4') {
  const t = (info.title || 'video').replace(/#\S+/g, '').replace(/[\\/:*?"<>|\r\n\t]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 60);
  const a = (info.handle || '').replace(/[^\w.-]/g, '');
  return ((a ? a + ' - ' : '') + (t || 'video') + ' [' + info.id + '].' + ext).trim();
}
