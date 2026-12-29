// tVideoAuto web – đo độ phân giải THẬT của file MP4 (đọc phần đầu file bằng Range, tìm hộp `tkhd` của rãnh hình).
// Dùng khi nền tảng không ghi rõ độ phân giải (Facebook: khoá "hd" chưa chắc là HD thật). File MP4 của Facebook để `moov` ở đầu
// (faststart); file để `moov` ở cuối thì không đo được → trả null (không đoán).
import { UA } from './tiktok.js';

/** đọc hộp tkhd trong bộ đệm → { w, h } của rãnh có hình (rãnh tiếng có w = h = 0) */
export function tkhdSize(buf) {
  const b = new Uint8Array(buf);
  const dv = new DataView(b.buffer, b.byteOffset, b.byteLength);
  for (let i = 4; i + 4 <= b.length; i++) {
    if (b[i] !== 0x74 || b[i + 1] !== 0x6b || b[i + 2] !== 0x68 || b[i + 3] !== 0x64) continue; // 'tkhd'
    const size = dv.getUint32(i - 4);
    const end = i - 4 + size;
    if (size < 84 || end > b.length) continue;
    const w = dv.getUint32(end - 8) >>> 16;
    const h = dv.getUint32(end - 4) >>> 16;
    if (w > 0 && h > 0 && w < 10000 && h < 10000) return { w, h };
  }
  return null;
}

/** tải theo chuyển hướng nhưng kiểm từng bước bằng ok(url) (chống SSRF: CDN được phép chuyển sang máy lạ → dừng);
 *  trả Response cuối, null khi bị chặn / quá nhiều bước */
export async function fetchHops(f, url, init, ok, max = 4) {
  let cur = url;
  for (let i = 0; i <= max; i++) {
    const r = await f(cur, { ...init, redirect: 'manual' });
    const loc = r.status >= 300 && r.status < 400 ? r.headers.get('location') : '';
    if (!loc) return r;
    let next;
    try { next = new URL(loc, cur).href; } catch { return null; }
    if (!/^https?:/i.test(next) || (ok && !ok(next))) return null;
    cur = next;
  }
  return null;
}

/** link MP4 → { w, h, size } hoặc null; đọc tối đa 256 KB đầu file, hết giờ thì bỏ */
export async function probeMp4(url, opt = {}) {
  const f = opt.fetch || fetch;
  const ctl = typeof AbortController === 'function' ? new AbortController() : null;
  const t = ctl ? setTimeout(() => ctl.abort(), opt.timeout || 5000) : null;
  try {
    const r = await fetchHops(f, url, { headers: { 'User-Agent': UA, Range: 'bytes=0-262143' }, signal: ctl ? ctl.signal : undefined }, opt.allowed);
    if (!r || (r.status !== 206 && r.status !== 200)) return null;
    const total = Number((/\/(\d+)$/.exec(r.headers.get('content-range') || '') || [])[1]) || (r.status === 200 ? Number(r.headers.get('content-length')) || 0 : 0);
    // đọc từng đoạn, dừng ở 256 KB (máy chủ bỏ qua Range vẫn không tải cả file)
    const reader = r.body.getReader();
    const parts = [];
    let n = 0;
    while (n < 262144) {
      const { done, value } = await reader.read();
      if (done) break;
      parts.push(value);
      n += value.length;
    }
    try {
      await reader.cancel();
    } catch {}
    const buf = new Uint8Array(n);
    let o = 0;
    for (const p of parts) {
      buf.set(p.subarray(0, Math.min(p.length, n - o)), o);
      o += p.length;
    }
    const s = tkhdSize(buf);
    return s ? { ...s, size: total } : null;
  } catch {
    return null;
  } finally {
    if (t) clearTimeout(t);
  }
}
