// tVideoAuto web – ghép / chuyển NGAY TRÊN TRÌNH DUYỆT người dùng (máy chủ chỉ chuyển dữ liệu, không render):
//  • muxFmp4(hình, tiếng): Facebook (và nền tảng phát kiểu DASH) để hình 1080p và tiếng ở 2 file MP4 phân mảnh (fMP4 – trình phát web
//    của nền tảng dùng MSE nên luôn là fMP4) → ghép thành một MP4 có cả hình lẫn tiếng, KHÔNG mã hoá lại (nhanh, giữ nguyên chất lượng).
//  • toMp3(file tiếng M4A/AAC): giải mã bằng trình duyệt (WebAudio) → mã hoá MP3 (lamejs – tải khi cần).
// Browser-side mux / convert: two fragmented MP4s (video + audio) → one MP4 without re-encoding; M4A → MP3 via WebAudio + lamejs.

const u32 = (b, o) => ((b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]) >>> 0;
const w32 = (b, o, v) => { b[o] = v >>> 24; b[o + 1] = (v >>> 16) & 255; b[o + 2] = (v >>> 8) & 255; b[o + 3] = v & 255; };
const typ = (b, o) => String.fromCharCode(b[o], b[o + 1], b[o + 2], b[o + 3]);

/** hộp con trong [s, e): { t, s (đầu hộp), h (cỡ đầu), e (cuối) } / child boxes */
export function boxes(b, s = 0, e = b.length) {
  const out = [];
  while (s + 8 <= e) {
    let n = u32(b, s), h = 8;
    const t = typ(b, s + 4);
    if (n === 1) { n = u32(b, s + 8) * 2 ** 32 + u32(b, s + 12); h = 16; }
    else if (n === 0) n = e - s;
    if (n < h || s + n > e) throw new Error('bad mp4 box ' + t);
    out.push({ t, s, h, e: s + n });
    s += n;
  }
  return out;
}
const kid = (b, x, t) => boxes(b, x.s + x.h, x.e).find((y) => y.t === t);
const kids = (b, x, t) => boxes(b, x.s + x.h, x.e).filter((y) => y.t === t);

function box(t, ...parts) {
  const n = 8 + parts.reduce((a, p) => a + p.length, 0);
  const o = new Uint8Array(n);
  w32(o, 0, n);
  for (let i = 0; i < 4; i++) o[4 + i] = t.charCodeAt(i);
  let p = 8;
  for (const x of parts) { o.set(x, p); p += x.length; }
  return o;
}

/** đọc một file fMP4: ftyp, moov (1 track), các cặp moof+mdat / parse one fragmented MP4 */
function parse(b, name) {
  const top = boxes(b);
  const moov = top.find((x) => x.t === 'moov');
  if (!moov) throw Object.assign(new Error(name + ': no moov'), { code: 'nomoov' });
  if (!kid(b, moov, 'mvex')) throw Object.assign(new Error(name + ': not fragmented'), { code: 'notfrag' });
  if (kid(b, moov, 'pssh')) throw Object.assign(new Error(name + ': encrypted'), { code: 'drm' });
  const traks = kids(b, moov, 'trak');
  if (traks.length !== 1) throw Object.assign(new Error(name + ': ' + traks.length + ' tracks'), { code: 'tracks' });
  const mdia = kid(b, traks[0], 'mdia');
  const mdhd = kid(b, mdia, 'mdhd');
  const ts = b[mdhd.s + mdhd.h] === 1 ? u32(b, mdhd.s + mdhd.h + 20) : u32(b, mdhd.s + mdhd.h + 12);
  const frags = [];
  for (let i = 0; i < top.length; i++) {
    if (top[i].t !== 'moof') continue;
    const md = top.slice(i + 1).find((x) => x.t === 'mdat' || x.t === 'moof');
    if (!md || md.t !== 'mdat') continue;
    const traf = kid(b, top[i], 'traf');
    const tfdt = traf && kid(b, traf, 'tfdt');
    let t = 0;
    if (tfdt) t = b[tfdt.s + tfdt.h] === 1 ? u32(b, tfdt.s + tfdt.h + 4) * 2 ** 32 + u32(b, tfdt.s + tfdt.h + 8) : u32(b, tfdt.s + tfdt.h + 4);
    frags.push({ moof: top[i], mdat: md, time: t / (ts || 1) });
  }
  if (!frags.length) throw Object.assign(new Error(name + ': no fragments'), { code: 'notfrag' });
  return { b, top, moov, trak: traks[0], trex: kid(b, kid(b, moov, 'mvex'), 'trex'), mvhd: kid(b, moov, 'mvhd'), frags };
}

const slice = (b, x) => b.slice(x.s, x.e);

/** đổi track_ID trong tkhd / set track_ID in tkhd */
function trakWithId(src, id) {
  const b = slice(src.b, src.trak);
  const t = boxes(b, 8).find((x) => x.t === 'tkhd');
  w32(b, t.s + t.h + (b[t.s + t.h] === 1 ? 20 : 12), id);
  return b;
}

function trexWithId(src, id) {
  if (!src.trex) {
    // tạo trex mặc định (không nên xảy ra – mvex luôn có trex) / default trex
    const o = new Uint8Array(24);
    w32(o, 4, id); w32(o, 8, 1);
    return box('trex', o);
  }
  const b = slice(src.b, src.trex);
  w32(b, 12, id);
  return b;
}

/** chép moof, sửa track_ID / số thứ tự / base_data_offset tuyệt đối / copy a moof with new ids */
function moofFor(src, f, id, seq, newPos) {
  const b = slice(src.b, f.moof);
  const mf = boxes(b, 8);
  for (const x of mf) {
    if (x.t === 'mfhd') w32(b, x.s + x.h + 4, seq);
    if (x.t !== 'traf') continue;
    for (const y of boxes(b, x.s + x.h, x.e)) {
      if (y.t !== 'tfhd') continue;
      const flags = u32(b, y.s + y.h) & 0xffffff;
      w32(b, y.s + y.h + 4, id);
      if (flags & 1) {
        // base_data_offset tuyệt đối (ít gặp) → dời theo vị trí mới của moof / absolute base offset → shift
        const old = u32(b, y.s + y.h + 8) * 2 ** 32 + u32(b, y.s + y.h + 12);
        const nv = old - f.moof.s + newPos;
        w32(b, y.s + y.h + 8, Math.floor(nv / 2 ** 32));
        w32(b, y.s + y.h + 12, nv >>> 0);
      }
    }
  }
  return b;
}

/**
 * Ghép hình (fMP4, 1 track) + tiếng (fMP4, 1 track) → MP4 phân mảnh 2 track. Không mã hoá lại.
 * Lỗi có `code`: notfrag (không phải fMP4 – dùng bản máy tính) · drm · tracks · nomoov.
 */
export function muxFmp4(videoBuf, audioBuf) {
  const v = parse(new Uint8Array(videoBuf), 'video');
  const a = parse(new Uint8Array(audioBuf), 'audio');
  const ftyp = v.top.find((x) => x.t === 'ftyp');
  const mvhd = slice(v.b, v.mvhd);
  // next_track_ID = 3 (byte cuối mvhd) / last field of mvhd
  w32(mvhd, mvhd.length - 4, 3);
  const moov = box('moov', mvhd, trakWithId(v, 1), trakWithId(a, 2), box('mvex', trexWithId(v, 1), trexWithId(a, 2)));
  const head = [ftyp ? slice(v.b, ftyp) : box('ftyp', new Uint8Array([105, 115, 111, 109, 0, 0, 2, 0, 105, 115, 111, 54, 109, 112, 52, 49])), moov];
  // xếp các mảnh theo thời gian (hình / tiếng xen kẽ – phát mượt, tua được) / interleave by decode time
  const all = [...v.frags.map((f) => ({ src: v, f, id: 1 })), ...a.frags.map((f) => ({ src: a, f, id: 2 }))].sort((x, y) => x.f.time - y.f.time || x.id - y.id);
  let pos = head.reduce((n, x) => n + x.length, 0);
  const parts = [...head];
  let seq = 1;
  for (const it of all) {
    const m = moofFor(it.src, it.f, it.id, seq++, pos);
    parts.push(m, it.src.b.subarray(it.f.mdat.s, it.f.mdat.e));
    pos += m.length + (it.f.mdat.e - it.f.mdat.s);
  }
  const out = new Uint8Array(pos);
  let p = 0;
  for (const x of parts) { out.set(x, p); p += x.length; }
  return out;
}

/** M4A / AAC (hoặc tiếng bất kỳ trình duyệt giải mã được) → MP3 (VBR ~ 192 kbps CBR) / audio → MP3 */
export async function toMp3(buf, onProgress = () => {}, kbps = 192) {
  const Ctx = globalThis.OfflineAudioContext || globalThis.webkitOfflineAudioContext;
  if (!Ctx) throw Object.assign(new Error('no WebAudio'), { code: 'noaudio' });
  const pcm = await new Ctx(2, 44100, 44100).decodeAudioData(buf.slice(0));
  const { Mp3Encoder } = await import('./vendor/lamejs.js');
  const ch = Math.min(2, pcm.numberOfChannels);
  const enc = new Mp3Encoder(ch, pcm.sampleRate, kbps);
  const L = pcm.getChannelData(0), R = ch > 1 ? pcm.getChannelData(1) : null;
  const toI16 = (f, s, n) => { const o = new Int16Array(n); for (let i = 0; i < n; i++) { const x = Math.max(-1, Math.min(1, f[s + i])); o[i] = x < 0 ? x * 32768 : x * 32767; } return o; };
  const out = [];
  const step = 1152 * 64;
  for (let s = 0; s < L.length; s += step) {
    const n = Math.min(step, L.length - s);
    const d = ch > 1 ? enc.encodeBuffer(toI16(L, s, n), toI16(R, s, n)) : enc.encodeBuffer(toI16(L, s, n));
    if (d.length) out.push(new Uint8Array(d));
    onProgress(s / L.length);
    await new Promise((r) => setTimeout(r, 0));   // nhả luồng giao diện / yield to the UI
  }
  const end = enc.flush();
  if (end.length) out.push(new Uint8Array(end));
  onProgress(1);
  return new Blob(out, { type: 'audio/mpeg' });
}

/** tải file qua /api/v1/file với tiến độ (byte) / fetch with progress */
export async function fetchBuf(url, onBytes = () => {}) {
  const r = await fetch(url);
  if (!r.ok || !r.body) throw Object.assign(new Error('HTTP ' + r.status), { code: 'net' });
  const total = Number(r.headers.get('content-length')) || 0;
  const rd = r.body.getReader();
  const chunks = [];
  let got = 0;
  for (;;) {
    const { done, value } = await rd.read();
    if (done) break;
    chunks.push(value);
    got += value.length;
    onBytes(got, total);
  }
  const o = new Uint8Array(got);
  let p = 0;
  for (const c of chunks) { o.set(c, p); p += c.length; }
  return o.buffer;
}

/** lưu Blob thành file (thẻ a download) / save a Blob */
export function saveBlob(blob, name) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  document.body.appendChild(a);
  a.click();
  setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 60000);
}
