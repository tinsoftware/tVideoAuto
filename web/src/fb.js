// tVideoAuto web – video Facebook công khai (video thường, Watch, Reels). Đọc trang công khai, lấy file MP4 liền tiếng có sẵn
// ("browser_native_hd_url" / "browser_native_sd_url" / "playable_url…", cùng cách tva_pagesrc.pas của bản máy tính).
// Không đăng nhập, không gửi cookie: video riêng tư / nhóm kín / Facebook bắt đăng nhập → từ chối (TvaError 'fblogin').
import { TvaError, UA } from './tiktok.js';
import { scanFb } from './scan.js';

// NGOẠI LỆ đã được chủ dự án đồng ý (12/2026): riêng trang Facebook gọi bằng nhãn trình duyệt Chrome – với UA thật của app,
// Facebook trả trang rút gọn chỉ có bản 720p; trang đầy đủ (vẫn KHÔNG đăng nhập) có danh sách luồng DASH tới 1080p / 1440p
// để ghép trên trình duyệt. Không gửi cookie, không vượt đăng nhập. Nền tảng khác vẫn dùng UA thật (tiktok.js UA).
export const FB_UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
const fbHeaders = (lang) => ({
  'User-Agent': FB_UA,
  Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
  'Accept-Language': lang === 'en' ? 'en-US,en;q=0.9' : 'vi-VN,vi;q=0.9,en;q=0.6',
  'Sec-Fetch-Mode': 'navigate',
  'Sec-Fetch-Dest': 'document',
  'Sec-Fetch-Site': 'none',
  'Upgrade-Insecure-Requests': '1',
});

const FB_HOST = /^(?:(?:www|m|web|mbasic|touch)\.)?(?:facebook\.com|fb\.com)$/i;
const FB_SHORT = /^(?:www\.)?fb\.watch$/i;
const FB_CDN = /(?:^|\.)fbcdn\.net$/i;

/** link → { id } (đã có số video) · { short: url } (cần mở chuyển hướng) · { other } · null */
export function parseFbUrl(raw) {
  let u;
  try {
    u = new URL(String(raw).trim());
  } catch {
    return null;
  }
  if (!/^https?:$/.test(u.protocol)) return null;
  if (FB_SHORT.test(u.hostname)) return /^\/[\w-]{4,}/.test(u.pathname) ? { short: 'https://fb.watch' + u.pathname } : { other: true };
  if (!FB_HOST.test(u.hostname)) return null;
  const id = idOf(u);
  if (id) return { id };
  if (/^\/share\/(?:v|r|p)\/[\w-]+/.test(u.pathname)) return { short: 'https://www.facebook.com' + u.pathname };
  return { other: true };
}

function idOf(u) {
  const v = u.searchParams.get('v') || u.searchParams.get('video_id');
  if (v && /^\d{5,25}$/.test(v) && /^\/(?:watch|video\.php|story\.php)?\/?$/.test(u.pathname)) return v;
  const m = /\/(?:reel|reels|videos|watch\/live)\/(?:[^/]+\/)*?(\d{5,25})(?:\/|$)/.exec(u.pathname);
  return m ? m[1] : '';
}

/** link chia sẻ (fb.watch, /share/v/, /share/r/) → số video, theo tối đa 4 lần chuyển hướng */
export async function expandFb(shortUrl, opt = {}) {
  const f = opt.fetch || fetch;
  let cur = opt.base ? opt.base + new URL(shortUrl).pathname : shortUrl;
  const trail = []; // ghi log: mã HTTP + đường dẫn từng bước (không ghi tham số)
  const start = cur;
  let chrome = false;   // đã thử lại bằng nhãn Chrome (UA thật bị đưa sang đăng nhập không kèm số video)
  for (let hop = 0; hop < 6; hop++) {
    let r;
    try {
      r = await f(cur, { redirect: 'manual', headers: chrome ? fbHeaders(opt.lang) : { 'User-Agent': UA } });
    } catch (e) {
      throw new TvaError('upstream', String(e && e.message));
    }
    const loc = r.headers.get('location');
    trail.push(r.status + (loc ? ' > ' + String(loc).replace(/[?#].*$/, '').slice(0, 120) : ''));
    if (!loc) {
      // không chuyển hướng mà trả trang: lấy link thật ở og:url / canonical
      const html = r.ok ? await r.text() : '';
      for (const re of [/<meta\s+property="og:url"\s+content="([^"]+)"/i, /<link\s+rel="canonical"\s+href="([^"]+)"/i, /<meta\s+property="al:(?:android|ios):url"\s+content="([^"]+)"/i]) {
        const m = re.exec(html);
        if (!m) continue;
        const raw = m[1].replace(/&amp;/g, '&');
        const app = /^fb:\/\/video\/?\?id=(\d{5,25})/.exec(raw); // fb://video/?id=…
        if (app) return app[1];
        try {
          const id = idOf(new URL(raw));
          if (id) return id;
        } catch {}
      }
      trail.push(html.length + ' bytes' + (/id="login_form"/.test(html) ? ' login_form' : ''));
      break;
    }
    let n;
    try {
      n = new URL(loc, cur);
    } catch {
      break;
    }
    if (/\/login/.test(n.pathname)) {
      // khách chưa đăng nhập bị đưa sang /login/?next=<link video thật> – link thật vẫn có số video (video công khai xem được không cần đăng nhập)
      try {
        const id = idOf(new URL(n.searchParams.get('next') || ''));
        if (id) return id;
      } catch {}
      if (!chrome) {
        chrome = true;
        cur = start;
        trail.push('retry chrome');
        continue;
      }
      console.log('fb share', trail.join(' | '));
      throw new TvaError('fblogin', 'login redirect: ' + trail.join(' | '));
    }
    const id = idOf(n);
    if (id) return id;
    // chỉ đi tiếp trong Facebook (chống SSRF: link chia sẻ chuyển sang máy lạ → dừng)
    if (!opt.base && !FB_HOST.test(n.hostname) && !FB_SHORT.test(n.hostname)) throw new TvaError('notfound', 'share: off-site ' + n.hostname);
    cur = opt.base ? opt.base + n.pathname + n.search : n.href;
  }
  throw new TvaError('notfound', 'share: no video id; ' + trail.join(' | '));
}

// chuỗi JSON đã thoát (\/ % …) → chuỗi thường
function unjson(s) {
  try {
    return JSON.parse('"' + s + '"');
  } catch {
    return '';
  }
}
const unhtml = (s) => String(s || '').replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>')
  // mã số ký tự (Facebook ghi og:title kiểu c&#x1ea3;m x&#xfa;c = "cảm xúc", emoji &#x1f631;)
  .replace(/&#x([0-9a-f]{1,6});/gi, (_, h) => { const c = parseInt(h, 16); return c > 0 && c <= 0x10ffff ? String.fromCodePoint(c) : ''; })
  .replace(/&#(\d{1,7});/g, (_, d) => { const c = Number(d); return c > 0 && c <= 0x10ffff ? String.fromCodePoint(c) : ''; });

/** tìm link MP4 của đúng video `id` trong mã trang (trang có cả video gợi ý khác) */
export function findFbVideo(html, id) {
  const KEYS = ['browser_native_hd_url', 'playable_url_quality_hd', 'browser_native_sd_url', 'playable_url', 'hd_src', 'sd_src'];
  // vùng quanh chỗ khai báo id video này; không thấy thì cả trang
  let lo = 0;
  let hi = html.length;
  for (const k of ['"videoId":"' + id + '"', '"video_id":"' + id + '"', '"id":"' + id + '"']) {
    const at = html.indexOf(k);
    if (at >= 0) {
      lo = Math.max(0, at - 20000);
      hi = Math.min(html.length, at + 20000);
      break;
    }
  }
  const part = html.slice(lo, hi);
  // bản HD rồi SD của đúng video này (mỗi khoá lấy link đầu tiên – gần chỗ khai báo id nhất)
  const out = [];
  for (const k of KEYS) {
    const re = new RegExp('"' + k + '":"((?:[^"\\\\]|\\\\.)+)"', 'g');
    let m;
    while ((m = re.exec(part))) {
      const u = unjson(m[1]);
      if (/^https?:\/\//.test(u)) {
        const hd = /hd/.test(k);
        if (!out.some((x) => x.url === u) && !out.some((x) => x.hd === hd)) out.push({ url: u, hd });
        break;
      }
    }
  }
  if (out.length) return { url: out[0].url, hd: out[0].hd, all: out.sort((a, b) => b.hd - a.hd) };
  // không có trong vùng quanh id (trang lớn / kiểu progressive_urls mới): quét cả trang, ghép link theo mã video gần nhất (scan.js)
  const found = scanFb(html);
  // trang chỉ khai báo đúng một video (chính video này) → link nào trên trang cũng là của nó, dù nằm xa chỗ khai báo id
  const ids = new Set([...html.matchAll(/"(?:videoId|video_id)":"(\d{6,25})"|"__typename":"Video","id":"(\d{6,25})"/g)].map((m) => m[1] || m[2]));
  const only = ids.size === 1 && ids.has(id);
  const hit = found.find((x) => x.id === id && (x.hd || x.sd)) ||
    (only && found.some((x) => x.hd || x.sd) ? { hd: (found.find((x) => x.hd) || {}).hd || '', sd: (found.find((x) => x.sd) || {}).sd || '' } : null);
  if (hit) {
    const all = [hit.hd && { url: hit.hd, hd: true }, hit.sd && hit.sd !== hit.hd && { url: hit.sd, hd: false }].filter(Boolean);
    return { url: all[0].url, hd: all[0].hd, all };
  }
  const og = /<meta\s+property="og:video(?::secure_url|:url)?"\s+content="([^"]+)"/i.exec(html);
  if (og) {
    const u = unhtml(og[1]);
    if (/^https?:\/\//.test(u)) return { url: u, hd: false, all: [{ url: u, hd: false }] };
  }
  return null;
}

export async function fetchFb(id, opt = {}) {
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://www.facebook.com';
  // thử lần lượt, lấy trang đầu tiên có link video: trang xem đầy đủ (nhãn Chrome – có DASH 1080p / 1440p) → trang /reel/
  // (nhãn Chrome) → trang xem với UA thật (từ máy chủ Cloudflare đôi khi chỉ cách này ra link) → khung nhúng (dưới)
  const honest = { 'User-Agent': UA, 'Accept-Language': opt.lang === 'en' ? 'en-US,en;q=0.8' : 'vi-VN,vi;q=0.9,en;q=0.6' };
  const isLogin = (x) => !!(x && x.url && /\/login|checkpoint/.test(new URL(x.url).pathname));
  const tries = [['watch-chrome', '/watch/?v=' + id, fbHeaders(opt.lang)], ['reel-chrome', '/reel/' + id + '/', fbHeaders(opt.lang)], ['watch', '/watch/?v=' + id, honest]];
  let html = '';
  let v = null;
  let loginWall = false;
  let lastStatus = 0;
  let netErr = '';
  let n404 = 0;
  const log = [];
  for (const [name, path, headers] of tries) {
    let r;
    try {
      r = await f(base + path, { redirect: 'follow', headers });
    } catch (e) {
      netErr = String(e && e.message);
      log.push(name + ':err');
      continue;
    }
    if (r.status === 429) throw new TvaError('busy');
    lastStatus = r.status;
    if (r.status === 404) {
      n404++;
      log.push(name + ':404');
      continue;
    }
    if (isLogin(r)) {
      loginWall = true;
      log.push(name + ':login');
      continue;
    }
    if (!r.ok) {
      log.push(name + ':' + r.status);
      continue;
    }
    const h = await r.text();
    const got = findFbVideo(h, id);
    log.push(name + ':' + (got ? 'ok' : 'nourl') + (/id="login_form"/.test(h) ? '+loginform' : ''));
    if (!html) html = h;   // tiêu đề / thời lượng / báo lỗi
    if (got) {
      html = h;
      v = got;
      break;
    }
  }
  console.log('fb', id, log.join(' '));
  if (!v && !html && !loginWall) {
    if (n404 === tries.length) throw new TvaError('notfound');
    if (n404 > 0 && !netErr && lastStatus === 404) throw new TvaError('notfound');
    if (netErr) throw new TvaError('upstream', netErr);
    throw new TvaError('blocked', 'HTTP ' + lastStatus);
  }
  let how = 'watch';
  if (!v) {
    // dự phòng: khung nhúng video công khai của Facebook (plugins/video.php – cùng nguồn với nút Nhúng của Facebook)
    try {
      const e = await f(base + '/plugins/video.php?show_text=false&href=' + encodeURIComponent('https://www.facebook.com/video.php?v=' + id), {
        redirect: 'follow',
        headers: { 'User-Agent': UA, 'Accept-Language': opt.lang === 'en' ? 'en-US,en;q=0.8' : 'vi-VN,vi;q=0.9,en;q=0.6' },   // khung nhúng: UA thật (nhãn Chrome từ máy chủ hay bị đẩy sang đăng nhập)
      });
      if (e.ok) {
        const eh = await e.text();
        v = findFbVideo(eh, id);
        how = 'embed';
        if (v && !html) html = eh;   // trang xem bị chặn: tiêu đề / thời lượng lấy từ khung nhúng
      }
    } catch {}
  }
  if (!v) {
    const login = loginWall || /id="login_form"|\/login\/\?next=/.test(html);
    // nhận ra video nhưng Facebook không đưa link file cho máy chủ → gợi ý mục Video riêng tư (dán mã nguồn) / bản máy tính
    const cnt = (k) => html.split(k).length - 1;
    const keys = ['browser_native', 'playable_url', 'progressive_url', 'hd_src', 'dash_manifest', 'BaseURL', '.mp4', 'videoId', id].map((k) => (k === id ? 'id' : k) + '=' + cnt(k)).join(' ');
    throw new TvaError(login ? 'fblogin' : 'fbnourl', 'no video url, ' + html.length + ' bytes, ' + keys);
  }
  console.log('fb', id, how);
  const meta = (p) => {
    const m = new RegExp('<meta\\s+property="og:' + p + '"\\s+content="([^"]*)"', 'i').exec(html);
    return m ? unhtml(m[1]) : '';
  };
  const ms = /"playable_duration_in_ms":(\d+)/.exec(html);
  const aud = findFbAudio(html);
  // Full HD (1080p…): Facebook để hình và tiếng ở 2 file DASH → trang GHÉP NGAY TRÊN TRÌNH DUYỆT (public/merge.js), máy chủ chỉ chuyển dữ liệu
  const dash = aud ? findFbDash(html).filter((d) => d.h > 720) : [];
  const owner = /"owner":\{"__typename":"(?:User|Page)","name":"((?:[^"\\]|\\.)*)"/.exec(html);
  return {
    id,
    title: (meta('title') || meta('description')).slice(0, 300),
    author: owner ? unjson(owner[1]) : '',
    handle: '',
    cover: meta('image'),
    duration: ms ? Number(ms[1]) / 1000 : 0,
    // index = vị trí trong mảng (/api/v1/file lấy theo vị trí) – bản DASH để cuối, worker xếp lại khi hiển thị (cao nhất trước)
    files: [
      ...v.all.map((x, i) => ({ index: i, part: 0, url: x.url, hd: x.hd, q: x.hd ? 'HD' : 'SD', duration: ms ? Number(ms[1]) / 1000 : 0 })),
      ...(aud ? [{ index: v.all.length, kind: 'audio', ext: 'm4a', url: aud }] : []),
      ...dash.map((d, i) => ({ index: v.all.length + 1 + i, part: 0, url: d.url, hd: true, h: d.h, q: d.h + 'p', codec: d.codec || '', merge: v.all.length, duration: ms ? Number(ms[1]) / 1000 : 0 })),
    ],
  };
}

/** bản tiếng riêng (audio/mp4) trong dash_manifest của trang – không cần ghép */
export function findFbAudio(html) {
  const s = String(html).replace(/\\+\//g, '/').replace(/\\+"/g, '"').replace(/\\+u0026|&amp;/g, '&').replace(/\\+u003[cC]/g, '<').replace(/\\+u003[eE]/g, '>').replace(/\\+n/g, ' ');
  const m = /<Representation\b[^>]*mimeType="audio\/mp4"[^>]*>[\s\S]*?<BaseURL>(https?:[^<]+)<\/BaseURL>/.exec(s);
  return m ? m[1] : '';
}

/**
 * bản hình riêng (video/mp4, chỉ hình) trong dash_manifest – cao nhất trước, mỗi độ cao một bản (bitrate lớn nhất).
 * Chỉ dùng khi có bản tiếng riêng (findFbAudio) để ghép trên trình duyệt.
 */
export function findFbDash(html) {
  const s = String(html).replace(/\\+\//g, '/').replace(/\\+"/g, '"').replace(/\\+u0026|&amp;/g, '&').replace(/\\+u003[cC]/g, '<').replace(/\\+u003[eE]/g, '>').replace(/\\+n/g, ' ');
  const by = new Map();
  for (const m of s.matchAll(/<Representation\b([^>]*)>([\s\S]*?)<\/Representation>/g)) {
    const a = m[1];
    if (!/mimeType="video\/mp4"/.test(a)) continue;
    const u = /<BaseURL>(https?:[^<]+)<\/BaseURL>/.exec(m[2]);
    const w = Number((/\bwidth="(\d+)"/.exec(a) || [])[1] || 0);
    const h = Number((/\bheight="(\d+)"/.exec(a) || [])[1] || 0);
    const bw = Number((/\bbandwidth="(\d+)"/.exec(a) || [])[1] || 0);
    const cod = (/\bcodecs="([^"]+)"/.exec(a) || [])[1] || '';
    if (!u || !w || !h) continue;
    const short = Math.min(w, h);   // video dọc: cạnh ngắn là "p"
    // cùng độ cao: ưu tiên mã hoá phát được ở mọi nơi (H.264 > H.265 > VP9 > AV1 – iPhone cũ / Windows chưa cài AV1 không mở được), rồi bitrate lớn
    const rank = /^avc1/.test(cod) ? 3 : /^(hvc1|hev1)/.test(cod) ? 2 : /^vp0?9/.test(cod) ? 1 : 0;
    const old = by.get(short);
    if (!old || rank > old.rank || (rank === old.rank && bw > old.bw)) by.set(short, { url: u[1], w, h: short, bw, rank, codec: cod });
  }
  return [...by.values()].sort((a, b) => b.h - a.h);
}

/** máy chủ file thuộc Facebook (*.fbcdn.net, https) – base: máy chủ giả khi kiểm thử */
export function allowedFbFile(url, base) {
  let u;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  if (base && u.origin === new URL(base).origin) return true;
  return u.protocol === 'https:' && FB_CDN.test(u.hostname);
}
