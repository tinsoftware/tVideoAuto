// tVideoAuto web – YouTube: video ở chất lượng có sẵn LIỀN TIẾNG (thường 360p – không cần ghép / render), âm thanh M4A, ảnh bìa.
// Đọc trang xem video công khai bằng UA thật, chỉ dùng định dạng YouTube trả link trực tiếp (`url`). KHÔNG giải mã chữ ký
// (signatureCipher), không giả ứng dụng YouTube, không proxy né chặn: YouTube không cho máy chủ tải thì vẫn còn ảnh bìa và
// hướng dẫn dùng bản máy tính. Full HD / 4K (hình + tiếng tách rời, cần ghép) → bản máy tính.
import { TvaError, UA } from './tiktok.js';

const YT_HOST = /^(?:(?:www|m|music)\.)?(?:youtube\.com|youtube-nocookie\.com)$/i;
const ID = /^[\w-]{11}$/;
// thứ tự thử ảnh bìa: lớn nhất trước (maxres chỉ có khi video được tải lên ≥ 720p)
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

/** cắt đối tượng JSON bắt đầu ở vị trí `at` (đếm ngoặc, bỏ qua chuỗi) */
export function jsonAt(s, at) {
  const st = s.indexOf('{', at);
  if (st < 0) return null;
  let d = 0;
  let q = false;
  for (let i = st; i < s.length; i++) {
    const c = s[i];
    if (q) {
      if (c === '\\') i++;
      else if (c === '"') q = false;
    } else if (c === '"') q = true;
    else if (c === '{') d++;
    else if (c === '}' && --d === 0) {
      try {
        return JSON.parse(s.slice(st, i + 1));
      } catch {
        return null;
      }
    }
  }
  return null;
}

/** ytInitialPlayerResponse → định dạng có link trực tiếp */
export function ytStreams(pr) {
  const sd = (pr && pr.streamingData) || {};
  const direct = (x) => x && typeof x.url === 'string' && /^https?:\/\//.test(x.url);
  const muxed = (sd.formats || []).filter((x) => direct(x) && /^video\/mp4/.test(x.mimeType || '')).sort((a, b) => (b.height || 0) - (a.height || 0) || (b.bitrate || 0) - (a.bitrate || 0));
  // âm thanh: M4A trước (máy nào cũng mở được), rồi WebM / Opus; trong mỗi loại bitrate cao trước
  const audio = (sd.adaptiveFormats || []).filter((x) => direct(x) && /^audio\/(?:mp4|webm)/.test(x.mimeType || ''))
    .sort((a, b) => (/^audio\/mp4/.test(b.mimeType) - /^audio\/mp4/.test(a.mimeType)) || (b.bitrate || 0) - (a.bitrate || 0));
  const seen = new Set();
  const uniq = (x) => {
    const k = (x.qualityLabel || x.height || '') + '|' + (x.mimeType || '').split(';')[0] + '|' + (x.audioQuality || '') + '|' + Math.round((x.bitrate || 0) / 16000);
    if (seen.has(k)) return false;
    seen.add(k);
    return true;
  };
  return { videos: muxed.filter(uniq), audios: audio.filter(uniq), video: muxed[0] || null, audio: audio[0] || null };
}

async function oembed(f, base, id) {
  try {
    const r = await f(base + '/oembed?format=json&url=' + encodeURIComponent('https://www.youtube.com/watch?v=' + id), {
      headers: { 'User-Agent': UA, Accept: 'application/json' },
    });
    if (r.status === 404 || r.status === 400) throw new TvaError('notfound');
    if (r.ok) return await r.json();
  } catch (e) {
    if (e instanceof TvaError) throw e;
  }
  return {};
}

export async function fetchYt(id, opt = {}) {
  if (!ID.test(id)) throw new TvaError('badurl');
  const f = opt.fetch || fetch;
  const base = opt.base || 'https://www.youtube.com';
  const img = opt.imgBase || 'https://i.ytimg.com';
  let pr = null;
  let why = '';
  try {
    const r = await f(base + '/watch?v=' + id + '&hl=' + (opt.lang === 'en' ? 'en' : 'vi'), {
      redirect: 'manual',
      headers: { 'User-Agent': UA, 'Accept-Language': opt.lang === 'en' ? 'en-US,en;q=0.8' : 'vi-VN,vi;q=0.9,en;q=0.6' },
    });
    if (r.ok) {
      const html = await r.text();
      const at = html.indexOf('ytInitialPlayerResponse');
      pr = at >= 0 ? jsonAt(html, at) : null;
      if (!pr) why = 'no player response, ' + html.length + ' bytes';
    } else why = 'watch HTTP ' + r.status;
  } catch (e) {
    why = 'watch ' + String(e && e.message);
  }
  const ps = (pr && pr.playabilityStatus) || {};
  const vd = (pr && pr.videoDetails) || {};
  let title = String(vd.title || '');
  let author = String(vd.author || '');
  if (ps.status === 'ERROR') throw new TvaError('notfound', ps.reason || '');
  if (!title) {
    const o = await oembed(f, base, id);
    title = String(o.title || '');
    author = String(o.author_name || '');
  }
  const ok = ps.status === 'OK';
  const st = ok ? ytStreams(pr) : { videos: [], audios: [], video: null, audio: null };
  if (!ok && !why) why = 'playability ' + (ps.status || '?') + ' ' + (ps.reason || '');
  if (ok && !st.video) why = 'no direct format';
  if (why) console.log('yt', id, why);
  const dur = Number(vd.lengthSeconds) || 0;
  const files = [];
  const size = (x) => Number(x.contentLength) || 0;
  for (const v of st.videos || []) files.push({ index: files.length, part: 0, url: v.url, q: v.qualityLabel || (v.height ? v.height + 'p' : ''), size: size(v), duration: dur });
  for (const a of st.audios || []) {
    const webm = /^audio\/webm/.test(a.mimeType);
    files.push({ index: files.length, kind: 'audio', ext: webm ? 'webm' : 'm4a', q: a.bitrate ? Math.round((a.averageBitrate || a.bitrate) / 1000) + ' kbps' : '', size: size(a), url: a.url, duration: dur });
  }
  files.push({ index: files.length, kind: 'image', urls: YT_THUMBS.map((n) => img + '/vi/' + id + '/' + n) });
  return {
    id,
    title: title.slice(0, 300),
    author,
    handle: '',
    cover: img + '/vi/' + id + '/hqdefault.jpg',
    duration: dur,
    // ghi chú cho trang: có video liền tiếng → Full HD cần bản máy tính; không có → YouTube chưa cho máy chủ tải
    note: st.video ? 'ythd' : vd.isLiveContent && !dur ? 'ytlive' : 'ytnovid',
    files,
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

/** file video / âm thanh chỉ từ máy chủ video của YouTube (*.googlevideo.com) */
export function allowedYtFile(url, base) {
  let u;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  if (base && u.origin === new URL(base).origin) return true;
  return u.protocol === 'https:' && /(?:^|\.)googlevideo\.com$/i.test(u.hostname);
}
