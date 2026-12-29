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

/* ───────── chuyển AV1 → H.264 ngay trên trình duyệt (máy không phát được AV1 – iPhone đời cũ) ─────────
   Facebook Full HD hay chỉ có AV1. Giải mã: WebCodecs VideoDecoder (Chrome / Edge / Android có sẵn AV1) hoặc dav1d WebAssembly của ogv.js
   (public/vendor/ogv-av1.*, chỉ tải khi cần); mã hoá lại H.264 bằng WebCodecs VideoEncoder (Safari iOS 16.4+ dùng chip phần cứng);
   tiếng AAC chép nguyên; đóng gói MP4 thường (mp4-muxer) – lưu vào ứng dụng Ảnh được. Không qua máy chủ. */

const u16 = (b, o) => (b[o] << 8) | b[o + 1];

/** một track của file MP4 phân mảnh: mã, cấu hình giải mã, các mẫu (khung hình / khung tiếng) theo thứ tự giải mã */
export function fmp4Track(buf) {
  const b = new Uint8Array(buf);
  const p = parse(b, 'track');
  const mdia = kid(b, p.trak, 'mdia');
  const mdhd = kid(b, mdia, 'mdhd');
  const ts = b[mdhd.s + mdhd.h] === 1 ? u32(b, mdhd.s + mdhd.h + 20) : u32(b, mdhd.s + mdhd.h + 12);
  const stsd = kid(b, kid(b, kid(b, mdia, 'minf'), 'stbl'), 'stsd');
  const ent = boxes(b, stsd.s + stsd.h + 8, stsd.e)[0];
  const t = { type: ent.t, timescale: ts || 1, samples: [] };
  const body = ent.s + 8;
  if (ent.t === 'mp4a') {
    t.channels = u16(b, body + 16);
    t.sampleRate = u16(b, body + 24);
    const esds = boxes(b, body + 28, ent.e).find((x) => x.t === 'esds');
    if (esds) t.asc = findAsc(b.subarray(esds.s + esds.h + 4, esds.e));
  } else {
    t.width = u16(b, body + 24);
    t.height = u16(b, body + 26);
    for (const c of boxes(b, body + 78, ent.e)) if (/^(av1C|avcC|hvcC|vpcC)$/.test(c.t)) { t.cfgType = c.t; t.cfg = b.slice(c.s + 8, c.e); }
  }
  // giá trị mặc định của track (trex)
  let dDur = 0, dSize = 0, dFlags = 0;
  if (p.trex) { dDur = u32(b, p.trex.s + 20); dSize = u32(b, p.trex.s + 24); dFlags = u32(b, p.trex.s + 28); }
  for (const f of p.frags) {
    for (const traf of kids(b, f.moof, 'traf')) {
      const tfhd = kid(b, traf, 'tfhd');
      let o = tfhd.s + tfhd.h;
      const fl = u32(b, o) & 0xffffff;
      o += 8;
      let base = f.moof.s, sDur = dDur, sSize = dSize, sFlags = dFlags;
      if (fl & 1) { base = u32(b, o) * 2 ** 32 + u32(b, o + 4); o += 8; }
      if (fl & 2) o += 4;
      if (fl & 8) { sDur = u32(b, o); o += 4; }
      if (fl & 0x10) { sSize = u32(b, o); o += 4; }
      if (fl & 0x20) { sFlags = u32(b, o); o += 4; }
      const tfdt = kid(b, traf, 'tfdt');
      let dts = 0;
      if (tfdt) dts = b[tfdt.s + tfdt.h] === 1 ? u32(b, tfdt.s + tfdt.h + 4) * 2 ** 32 + u32(b, tfdt.s + tfdt.h + 8) : u32(b, tfdt.s + tfdt.h + 4);
      for (const trun of kids(b, traf, 'trun')) {
        let q = trun.s + trun.h;
        const tf = u32(b, q) & 0xffffff, ver = b[q], n = u32(b, q + 4);
        q += 8;
        let pos = base;
        if (tf & 1) { pos = base + (u32(b, q) | 0); q += 4; }
        let first = -1;
        if (tf & 4) { first = u32(b, q); q += 4; }
        for (let i = 0; i < n; i++) {
          let dur = sDur, size = sSize, sf = sFlags, cto = 0;
          if (tf & 0x100) { dur = u32(b, q); q += 4; }
          if (tf & 0x200) { size = u32(b, q); q += 4; }
          if (tf & 0x400) { sf = u32(b, q); q += 4; }
          if (tf & 0x800) { cto = ver ? (u32(b, q) | 0) : u32(b, q); q += 4; }
          if (i === 0 && first >= 0) sf = first;
          t.samples.push({ data: b.subarray(pos, pos + size), dts, cts: dts + cto, dur, key: !((sf >> 16) & 1) });
          pos += size;
          dts += dur;
        }
      }
    }
  }
  return t;
}

/** AudioSpecificConfig trong esds (ES_Descr 3 → DecoderConfig 4 → DecSpecificInfo 5) */
function findAsc(d) {
  let i = 0;
  const len = () => { let n = 0; for (let k = 0; k < 4; k++) { const c = d[i++]; n = (n << 7) | (c & 0x7f); if (!(c & 0x80)) break; } return n; };
  while (i < d.length) {
    const tag = d[i++], n = len();
    if (tag === 3) { const fl = d[i + 2]; i += 3; if (fl & 0x80) i += 2; if (fl & 0x40) i += 1 + d[i]; if (fl & 0x20) i += 2; continue; }
    if (tag === 4) { i += 13; continue; }
    if (tag === 5) return d.slice(i, i + n);
    i += n;
  }
  return null;
}

/** chuỗi mã AV1 (av01.P.LLT.DD) từ hộp av1C */
function av1Codec(c) {
  if (!c || c.length < 4) return 'av01.0.08M.08';
  const prof = c[1] >> 5, lvl = c[1] & 31, tier = c[2] >> 7, hbd = (c[2] >> 6) & 1, twelve = (c[2] >> 5) & 1;
  return `av01.${prof}.${String(lvl).padStart(2, '0')}${tier ? 'H' : 'M'}.${hbd ? (twelve ? '12' : '10') : '08'}`;
}

/** nạp bộ giải AV1 WebAssembly (ogv.js – script thường, đặt hàm OGVDecoderVideoAV1W toàn cục) */
async function ogvAv1(W, H) {
  if (!globalThis.OGVDecoderVideoAV1W) {
    await new Promise((res, rej) => {
      const sc = document.createElement('script');
      sc.src = new URL('./vendor/ogv-av1.js', import.meta.url).href;
      sc.onload = res;
      sc.onerror = () => rej(Object.assign(new Error('load ogv-av1'), { code: 'nodec' }));
      document.head.appendChild(sc);
    });
  }
  const d = await globalThis.OGVDecoderVideoAV1W({
    videoFormat: { width: W, height: H, chromaWidth: (W + 1) >> 1, chromaHeight: (H + 1) >> 1, cropLeft: 0, cropTop: 0, cropWidth: W, cropHeight: H, displayWidth: W, displayHeight: H },
    locateFile: () => new URL('./vendor/ogv-av1.wasm', import.meta.url).href,
  });
  await new Promise((r) => d.init(r));
  return d;
}

/** máy phát được AV1 không (WebCodecs / thẻ video) */
export function canPlayAv1() {
  try {
    if (globalThis.MediaSource && MediaSource.isTypeSupported('video/mp4; codecs="av01.0.08M.08"')) return true;
    return !!document.createElement('video').canPlayType('video/mp4; codecs="av01.0.08M.08"');
  } catch { return false; }
}

/** mã hoá H.264 trên trình duyệt được không (WebCodecs VideoEncoder) */
export async function canEncodeH264(w = 1080, h = 1920) {
  try {
    if (!globalThis.VideoEncoder) return false;
    const r = await VideoEncoder.isConfigSupported({ codec: avcCodec(w, h), width: w, height: h, bitrate: 6e6, framerate: 30 });
    return !!r.supported;
  } catch { return false; }
}

// H.264 High; mức theo số macroblock của khung (1080×1920 dọc = 4.0, 1440p / 2K = 5.0)
const avcCodec = (w, h) => (Math.ceil(w / 16) * Math.ceil(h / 16) <= 8192 ? 'avc1.640028' : 'avc1.640032');

/**
 * Hình AV1 (fMP4) + tiếng AAC (fMP4) → MP4 H.264 + AAC. onProgress(0..1, 'decode'). opts.forceWasm: luôn dùng bộ giải WebAssembly (thử nghiệm).
 * Lỗi có `code`: noenc (không mã hoá H.264 được) · nodec (không giải AV1 được) · notfrag …
 */
export async function toH264(videoBuf, audioBuf, onProgress = () => {}, opts = {}) {
  const v = fmp4Track(videoBuf);
  const a = audioBuf ? fmp4Track(audioBuf) : null;
  if (v.type !== 'av01') throw Object.assign(new Error('not av1: ' + v.type), { code: 'notav1' });
  const W = v.width, H = v.height, N = v.samples.length;
  const us = (t, ts) => Math.round((t * 1e6) / ts);
  const fps = N > 1 ? Math.max(1, Math.min(60, Math.round((N * v.timescale) / (v.samples[N - 1].dts - v.samples[0].dts + v.samples[N - 1].dur)))) : 30;
  const codec = avcCodec(W, H);
  const bitrate = Math.min(12e6, Math.max(2e6, Math.round(W * H * fps * 0.12)));
  const ecfg = { codec, width: W, height: H, bitrate, framerate: fps, avc: { format: 'avc' }, latencyMode: 'quality' };
  if (!globalThis.VideoEncoder || !(await VideoEncoder.isConfigSupported(ecfg)).supported) throw Object.assign(new Error('no h264 encoder'), { code: 'noenc' });
  const { Muxer, ArrayBufferTarget } = await import('./vendor/mp4-muxer.mjs');
  const mux = new Muxer({
    target: new ArrayBufferTarget(),
    video: { codec: 'avc', width: W, height: H, frameRate: fps },
    audio: a && a.asc ? { codec: 'aac', numberOfChannels: a.channels || 2, sampleRate: a.sampleRate || 44100 } : undefined,
    fastStart: 'in-memory',
    firstTimestampBehavior: 'offset',
  });
  let encErr = null;
  const enc = new VideoEncoder({ output: (chunk, meta) => mux.addVideoChunk(chunk, meta), error: (e) => (encErr = e) });
  enc.configure(ecfg);
  let done = 0;
  const encodeFrame = async (frame) => {
    enc.encode(frame, { keyFrame: done % (fps * 2) === 0 });
    frame.close();
    done++;
    onProgress(done / N, 'encode');
    while (enc.encodeQueueSize > 4) await new Promise((r) => setTimeout(r, 2));
    if (encErr) throw encErr;
  };
  // giải mã: WebCodecs nếu được, không thì dav1d WebAssembly (ogv.js)
  const dcfg = { codec: av1Codec(v.cfg), codedWidth: W, codedHeight: H };
  if (v.cfg) dcfg.description = v.cfg;
  let useWc = !opts.forceWasm && !!globalThis.VideoDecoder;
  if (useWc) { try { useWc = !!(await VideoDecoder.isConfigSupported(dcfg)).supported; } catch { useWc = false; } }
  // lỗi giữa chừng: đóng khung hình còn chờ + bộ giải / mã hoá (iOS giữ phiên giải mã phần cứng, lần thử sau dễ hỏng)
  const pending = [];
  let dec = null, d = null;
  try {
  if (useWc) {
    let decErr = null;
    dec = new VideoDecoder({ output: (f) => pending.push(f), error: (e) => (decErr = e) });
    dec.configure(dcfg);
    for (const s of v.samples) {
      dec.decode(new EncodedVideoChunk({ type: s.key ? 'key' : 'delta', timestamp: us(s.cts, v.timescale), duration: us(s.dur, v.timescale), data: s.data }));
      while (dec.decodeQueueSize > 4 || pending.length > 4) {
        while (pending.length) await encodeFrame(pending.shift());
        await new Promise((r) => setTimeout(r, 1));
      }
      if (decErr) throw Object.assign(decErr, { code: 'nodec' });
      while (pending.length) await encodeFrame(pending.shift());
    }
    await dec.flush();
    while (pending.length) await encodeFrame(pending.shift());
  } else {
    // máy không có bộ giải AV1 (iPhone đời cũ…): dav1d WebAssembly của ogv.js (public/vendor/ogv-av1.*, MIT + dav1d BSD)
    d = await ogvAv1(W, H);
    const order = v.samples.map((s) => s.cts).sort((x, y) => x - y);
    let outN = 0, last = null;
    for (const s of v.samples) {
      const ok = await new Promise((r) => d.processFrame(s.data.slice().buffer, r));
      const fb = d.frameBuffer;
      if (!ok || !fb || fb === last) continue;
      last = fb;
      const fw = fb.format.width, fh = fb.format.height;
      const ys = fb.y.stride, us_ = fb.u.stride, vs = fb.v.stride;
      const buf = new Uint8Array(fb.y.bytes.length + fb.u.bytes.length + fb.v.bytes.length);
      buf.set(fb.y.bytes, 0);
      buf.set(fb.u.bytes, fb.y.bytes.length);
      buf.set(fb.v.bytes, fb.y.bytes.length + fb.u.bytes.length);
      const ts = order[Math.min(outN, order.length - 1)];
      outN++;
      const frame = new VideoFrame(buf, {
        format: 'I420', codedWidth: fw, codedHeight: fh, timestamp: us(ts, v.timescale), duration: us(s.dur, v.timescale),
        layout: [{ offset: 0, stride: ys }, { offset: fb.y.bytes.length, stride: us_ }, { offset: fb.y.bytes.length + fb.u.bytes.length, stride: vs }],
      });
      await encodeFrame(frame);
      if (outN % 6 === 0) await new Promise((r) => setTimeout(r, 0));   // nhả luồng giao diện
    }
    if (!outN) throw Object.assign(new Error('av1 wasm: no frames'), { code: 'nodec' });
  }
  await enc.flush();
  } finally {
    for (const fr of pending.splice(0)) { try { fr.close(); } catch {} }
    try { if (dec && dec.state !== 'closed') dec.close(); } catch {}
    try { if (d && d.close) d.close(); } catch {}
    try { if (enc.state !== 'closed') enc.close(); } catch {}
  }
  if (encErr) throw encErr;
  // tiếng: chép nguyên khung AAC
  if (a && a.asc) {
    const meta = { decoderConfig: { codec: 'mp4a.40.2', numberOfChannels: a.channels || 2, sampleRate: a.sampleRate || 44100, description: a.asc } };
    let first = true;
    for (const s of a.samples) {
      mux.addAudioChunkRaw(s.data, 'key', us(s.dts, a.timescale), us(s.dur, a.timescale), first ? meta : undefined);
      first = false;
    }
  }
  mux.finalize();
  onProgress(1, 'done');
  return new Blob([mux.target.buffer], { type: 'video/mp4' });
}
