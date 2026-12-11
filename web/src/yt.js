// tVideoAuto web – YouTube: chỉ ẢNH BÌA (thumbnail công khai ở i.ytimg.com) + tên video / kênh qua oEmbed công khai.
// Video YouTube không tải trên máy chủ (YouTube chặn IP máy chủ, Full HD phải ghép hình + tiếng; không dùng proxy né chặn)
// → hướng dẫn dùng bản máy tính.
import { TvaError, UA } from './tiktok.js';

const YT_HOST = /^(?:(?:www|m|music)\.)?(?:youtube\.com|youtube-nocookie\.com)$/i;
const ID = /^[\w-]{11}$/;
// thứ tự thử: lớn nhất trước (maxres chỉ có khi video được tải lên ≥ 720p)
export const YT_THUMBS = ['maxresdefault.jpg', 'sddefault.jpg', 'hqdefault.jpg'];

/** link → { id } · { other } · null */
export function parseYtUrl(raw) {
  let u;
  try {
    u = new URL(String(raw).trim());
  } catch {
    return null;
  }
  if (!/^https?:$/.test(u.protocol)) return null;
  let id = '';
  if (/^(?:www\.)?youtu\.be$/i.test(u.hostname)) id = u.pathname.split('/')[1] || '';
  else if (YT_HOST.test(u.hostname)) {
    id = u.searchParams.get('v') || '';
    const m = /^\/(?:shorts|live|embed|v)\/([\w-]{11})/.exec(u.pathname);
    if (m) id = m[1];
  } else return null;
  return ID.test(id) ? { id } : { other: true };
}

export async function fetchYt(id, opt = {}) {
  if (!ID.test(id)) throw new TvaError('badurl');
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://www.youtube.com';
  const img = opt.imgBase || 'https://i.ytimg.com';
  let title = '';
  let author = '';
  try {
    const r = await f(base + '/oembed?format=json&url=' + encodeURIComponent('https://www.youtube.com/watch?v=' + id), {
      headers: { 'User-Agent': UA, Accept: 'application/json' },
    });
    if (r.status === 404 || r.status === 400) throw new TvaError('notfound');
    if (r.ok) {
      const j = await r.json();
      title = String(j.title || '').slice(0, 300);
      author = String(j.author_name || '');
    }
    // 401/403 (tắt nhúng / giới hạn) hoặc lỗi khác: vẫn cho tải ảnh bìa, chỉ thiếu tên
  } catch (e) {
    if (e instanceof TvaError) throw e;
  }
  return {
    id,
    title,
    author,
    handle: '',
    cover: img + '/vi/' + id + '/hqdefault.jpg',
    duration: 0,
    image: true,
    files: [{ index: 0, kind: 'image', urls: YT_THUMBS.map((n) => img + '/vi/' + id + '/' + n) }],
  };
}

/** ảnh bìa chỉ lấy từ i.ytimg.com (base: máy chủ giả khi kiểm thử) */
export function allowedYtImage(url, base) {
  let u;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  if (base && u.origin === new URL(base).origin) return true;
  return u.protocol === 'https:' && u.hostname === 'i.ytimg.com' && /^\/vi\/[\w-]{11}\/\w+\.jpg$/.test(u.pathname);
}
