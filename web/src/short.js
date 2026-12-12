// Link rút gọn chung (bit.ly, t.co, tinyurl…) → link thật: đọc chuyển hướng (không tải nội dung), chỉ đi tiếp khi điểm đến
// vẫn là dịch vụ rút gọn đã biết – điểm đến khác (nền tảng video, trang bất kỳ) trả về nguyên để nhận dạng lại, không gọi tới (chống SSRF).
import { TvaError, UA } from './tiktok.js';

export const SHORT_HOSTS = ['bit.ly', 'bitly.com', 't.co', 'tinyurl.com', 'goo.gl', 'ow.ly', 'is.gd', 'buff.ly', 'shorturl.at', 'rb.gy',
  'cutt.ly', 's.id', 'tiny.cc', 't.ly', 'rebrand.ly', 'lnkd.in', 'shorturl.asia', 'v.gd', 'surl.li', 'bom.so', 'urlz.fr', 'linktr.ee'];
export const SHORT_RE = new RegExp('^(?:www\\.)?(?:' + SHORT_HOSTS.map((h) => h.replace(/\./g, '\\.')).join('|') + ')$', 'i');

/** link có thuộc dịch vụ rút gọn chung không */
export function isShortener(raw) {
  try {
    const u = new URL(String(raw).trim());
    return /^https?:$/.test(u.protocol) && SHORT_RE.test(u.hostname) && u.pathname.length > 1;
  } catch {
    return false;
  }
}

/** theo tối đa 5 lần chuyển hướng → link đích (opt.base: máy chủ giả khi kiểm thử) */
export async function unshorten(raw, opt = {}) {
  const f = opt.fetch || fetch;
  let cur = new URL(String(raw).trim());
  for (let hop = 0; hop < 5; hop++) {
    const at = opt.base ? opt.base + '/' + cur.hostname + cur.pathname + cur.search : cur.href;
    let r;
    try {
      r = await f(at, { method: 'GET', redirect: 'manual', headers: { 'User-Agent': UA } });
    } catch (e) {
      throw new TvaError('upstream', 'short: ' + (e?.message || e));
    }
    const loc = r.headers.get('location');
    // t.co trả trang có <meta http-equiv="refresh"> / location.replace thay vì 301 khi không phải trình duyệt
    let next = loc;
    if (!next && r.status === 200) {
      const html = (await r.text()).slice(0, 20000);
      next = /<meta[^>]+http-equiv=["']?refresh["']?[^>]+url=([^"'>\s]+)/i.exec(html)?.[1] || /location\.replace\(["']([^"']+)/.exec(html)?.[1] || '';
      next = next.replace(/\\\//g, '/').replace(/&amp;/g, '&');
    }
    if (!next) break;
    let n;
    try {
      n = new URL(next, cur);
    } catch {
      break;
    }
    if (!/^https?:$/.test(n.protocol)) break;
    if (!SHORT_RE.test(n.hostname)) return n.href;
    cur = n;
  }
  throw new TvaError('notfound', 'short: no target');
}
