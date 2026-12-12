// tVideoAuto web – video trong bài đăng X (Twitter) công khai qua máy chủ nhúng bài (cdn.syndication.twimg.com – cùng nguồn
// với khung nhúng bài X trên các trang web). Không đăng nhập; bài cần đăng nhập / giới hạn tuổi / đã xóa thì từ chối.
import { TvaError, UA } from './tiktok.js';

// x.com, twitter.com + các trang xem trước hay được chia sẻ (fxtwitter, vxtwitter, fixupx, fixvx) – cùng số bài
const X_HOST = /^(?:www\.|mobile\.|d\.)?(?:x\.com|twitter\.com|fxtwitter\.com|vxtwitter\.com|fixupx\.com|fixvx\.com|twittpr\.com)$/i;
const X_CDN = /^video\.twimg\.com$/i;

/** link → { id } hoặc null */
export function parseXUrl(raw) {
  let u;
  try {
    u = new URL(String(raw).trim());
  } catch {
    return null;
  }
  if (!/^https?:$/.test(u.protocol) || !X_HOST.test(u.hostname)) return null;
  const m = /\/status(?:es)?\/(\d{5,25})/.exec(u.pathname);
  return m ? { id: m[1] } : { other: true };
}

// mã kiểm tra của máy chủ nhúng (tính từ ID bài, như thư viện react-tweet)
export const xToken = (id) => ((Number(id) / 1e15) * Math.PI).toString(36).replace(/(0+|\.)/g, '');

export async function fetchX(id, opt = {}) {
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://cdn.syndication.twimg.com';
  let r;
  try {
    r = await f(base + '/tweet-result?id=' + id + '&lang=' + (opt.lang === 'en' ? 'en' : 'vi') + '&token=' + xToken(id), {
      headers: { 'User-Agent': UA, Accept: 'application/json' },
    });
  } catch (e) {
    throw new TvaError('upstream', String(e && e.message));
  }
  if (r.status === 404) throw new TvaError('notfound');
  if (r.status === 429) throw new TvaError('busy');
  if (!r.ok) throw new TvaError('blocked', 'HTTP ' + r.status);
  let j;
  try {
    j = await r.json();
  } catch {
    throw new TvaError('blocked', 'bad json');
  }
  if (!j || j.__typename === 'TweetTombstone' || !j.id_str) throw new TvaError(j && j.__typename === 'TweetTombstone' ? 'private' : 'notfound');
  const vids = (j.mediaDetails || []).filter((m) => m && (m.type === 'video' || m.type === 'animated_gif') && m.video_info);
  if (!vids.length) throw new TvaError('novideo');
  // mỗi video mọi bản MP4 (bitrate cao trước); độ phân giải lấy từ link …/vid/…/1280x720/…
  const files = [];
  let part = 0;
  for (const m of vids) {
    const mp4 = (m.video_info.variants || []).filter((v) => v.content_type === 'video/mp4' && v.url).sort((a, b) => (b.bitrate || 0) - (a.bitrate || 0));
    if (!mp4.length) continue;
    for (const v of mp4) {
      const wh = /\/(\d{2,5})x(\d{2,5})\//.exec(v.url);
      const h = wh ? Math.min(Number(wh[1]), Number(wh[2])) : 0;
      files.push({ index: files.length, part, url: v.url, q: h ? h + 'p' : v.bitrate ? Math.round(v.bitrate / 1000) + ' kbps' : '', hd: h >= 720, cover: m.media_url_https || '', duration: (m.video_info.duration_millis || 0) / 1000 });
    }
    part++;
  }
  if (!files.length) throw new TvaError('novideo');
  return {
    id: String(j.id_str),
    title: String(j.text || '').replace(/\s*https:\/\/t\.co\/\w+\s*$/, '').slice(0, 300),
    author: (j.user && j.user.name) || '',
    handle: (j.user && j.user.screen_name) || '',
    cover: files[0].cover,
    duration: files[0].duration,
    files,
  };
}

export function allowedXFile(url, base) {
  let u;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  if (base && u.origin === new URL(base).origin) return true;
  return u.protocol === 'https:' && X_CDN.test(u.hostname);
}
