// tVideoAuto web – tìm video Facebook trong MÃ NGUỒN TRANG người dùng tự mở (view-source) rồi dán vào trang /facebook.
// Chạy NGAY TRÊN TRÌNH DUYỆT của người dùng: mã nguồn chứa mã phiên đăng nhập Facebook của họ → không bao giờ gửi lên máy chủ.
// Hàm tự chứa (không dùng biến / hàm bên ngoài) để page.js nhúng bằng scanFb.toString(); kiểm thử bằng node.
// Bản JS rút gọn của src/tva_pagesrc.pas (bản máy tính): link HD / SD quanh "videoId", ghép theo mã video gần nhất,
// thời lượng / tiêu đề / ảnh bìa của đúng video đó; không có JSON thì og:video, <video src>.

/** mã nguồn → [{ id, hd, sd, dur, title, thumb }] theo thứ tự xuất hiện trên trang (bài đăng → bình luận → story) */
export function scanFb(src) {
  let h = String(src || '');
  if (h.indexOf('&quot;videoId&quot;') >= 0 || h.indexOf('&quot;playable_url') >= 0) h = h.replace(/&quot;/g, '"').replace(/&amp;/g, '&');
  const URLK = ['browser_native_hd_url', 'playable_url_quality_hd', 'hd_src', 'browser_native_sd_url', 'playable_url', 'sd_src', 'progressive_url'];
  const IDK = ['"videoId":"', '"video_id":"', '"__typename":"Video","id":"'];
  const un = (s) => {
    try {
      return JSON.parse('"' + s + '"');
    } catch (e) {
      return '';
    }
  };
  const strAt = (p) => {
    const m = /^((?:[^"\\]|\\.){0,8000})"/.exec(h.slice(p, p + 16010));
    return m ? un(m[1]) : '';
  };
  const numAt = (p, min) => {
    const m = /^\d+/.exec(h.slice(p, p + 30));
    return m && m[0].length >= min ? m[0] : '';
  };
  const ids = [];
  for (const k of IDK) {
    for (let i = h.indexOf(k); i >= 0; i = h.indexOf(k, i + 1)) {
      const d = numAt(i + k.length, 6);
      if (d) ids.push([i, d]);
    }
  }
  ids.sort((a, b) => a[0] - b[0]);
  // mã video gần vị trí p nhất; khoá nằm SAU p tính xa gấp đôi (Facebook ghi id trước link)
  const idNear = (p) => {
    let best = '';
    let bd = Infinity;
    for (const [k, d] of ids) {
      if (k < p - 2500) continue;
      if (k > p + 1500) break;
      const dist = k > p ? (k - p) * 2 : p - k;
      if (dist < bd) {
        bd = dist;
        best = d;
      }
    }
    return best;
  };
  const other = (a, b, id) => ids.some(([k, d]) => k >= Math.min(a, b) && k < Math.max(a, b) && d !== id);
  // chỗ bắt đầu khai báo video id gần nhất phía trước p (thông tin trước đó thuộc đối tượng khác)
  const start = (p, id) => {
    const f = ids.find(([k, d]) => d === id && k >= p - 2500 && k <= p);
    return f ? f[0] : Math.max(0, p - 2500);
  };
  const near = (key, p, id) => {
    let r = -1;
    for (let i = h.indexOf(key, id ? start(p, id) : Math.max(0, p - 2500)); i >= 0 && i < p + 2500; i = h.indexOf(key, i + 1)) {
      if ((r < 0 || Math.abs(i - p) < Math.abs(r - p)) && !other(i, p, id)) r = i;
    }
    return r;
  };
  const out = [];
  const extra = (v, p) => {
    let k;
    if (!v.dur && (k = near('"playable_duration_in_ms":', p, v.id)) >= 0) v.dur = Number(numAt(k + 26, 1)) / 1000 || 0;
    if (!v.dur && (k = near('"length_in_second":', p, v.id)) >= 0) v.dur = Number(numAt(k + 19, 1)) || 0;
    if (!v.title && (k = near('"title":{"text":"', p, v.id)) >= 0) {
      const t = strAt(k + 17).trim();
      if (t.length <= 200) v.title = t;
    }
    for (const key of ['"preferred_thumbnail":{"image":{"uri":"', '"thumbnailImage":{"uri":"']) {
      if (!v.thumb && (k = near(key, p, v.id)) >= 0) {
        const t = strAt(k + key.length);
        if (/^https:\/\//.test(t)) v.thumb = t;
      }
    }
  };
  const base = (u) => u.split('?')[0];
  for (const k of URLK) {
    const key = '"' + k + '":"';
    for (let i = h.indexOf(key); i >= 0; i = h.indexOf(key, i + 1)) {
      const u = strAt(i + key.length);
      if (!/^https?:\/\//.test(u)) continue;
      const id = idNear(i);
      let v = id ? out.find((x) => x.id === id) : out.find((x) => !x.id && (base(x.hd) === base(u) || base(x.sd) === base(u)));
      if (!v) out.push((v = { id, at: i, hd: '', sd: '', dur: 0, title: '', thumb: '' }));
      v.at = Math.min(v.at, i);
      // progressive_urls (kiểu mới): [{"progressive_url":"…","metadata":{"quality":"HD"}}, …]
      let isHd = /hd/.test(k);
      if (k === 'progressive_url') {
        const rest = h.slice(i + key.length, i + 6000);
        const end = rest.indexOf('"progressive_url"');
        isHd = /"quality":"HD"/.test(end >= 0 ? rest.slice(0, end) : rest);
      }
      if (isHd) {
        if (!v.hd) v.hd = u;
      } else if (!v.sd) v.sd = u;
      extra(v, i);
    }
  }
  // mã video không kèm link file (VD video trong bình luận chưa phát) → người dùng thử link /watch/?v= (video công khai)
  for (const [k, d] of ids) {
    if (!out.some((x) => x.id === d)) {
      const v = { id: d, at: k, hd: '', sd: '', dur: 0, title: '', thumb: '' };
      extra(v, k);
      out.push(v);
    }
  }
  // không có JSON (trang rút gọn / đã lưu): thẻ meta og:video, <video src>, <source src>
  if (!out.length) {
    const re = /<(?:meta\s+property="og:video(?::secure_url|:url)?"\s+content|video\b[^>]*?\ssrc|source\b[^>]*?\ssrc)="([^"]+)"/gi;
    for (let m; (m = re.exec(h)); ) {
      const u = m[1].replace(/&amp;/g, '&');
      if (/^https?:\/\//.test(u) && !out.some((x) => x.sd === u)) out.push({ id: '', at: m.index, hd: '', sd: u, dur: 0, title: '', thumb: '' });
    }
  }
  return out.sort((a, b) => a.at - b.at).map(({ id, hd, sd, dur, title, thumb }) => ({ id, hd, sd, dur, title, thumb }));
}
