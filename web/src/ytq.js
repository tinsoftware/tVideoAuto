/**
 * Bộ đếm tải lên YouTube dùng chung giữa các máy (bản máy tính – tva_ytquota.pas).
 * Hạn mức YouTube Data API tính theo DỰ ÁN Google (một Client ID / Client Secret), đặt lại lúc 0h giờ Thái Bình Dương; một khoá
 * có thể chạy trên nhiều máy → mỗi máy báo lượt tải lên về đây, đọc lại tổng. Google không có API đọc hạn mức còn lại, nên đây
 * là số đếm của tVideoAuto (video tải lên tay trên YouTube Studio không tính).
 *   POST /api/v1/ytq   Authorization: Bearer <SHA-256 hex của "client_id|client_secret">   body {ev?, ch?, chn?, m?, v?}
 *     ev: ok (tải lên xong) · quota (Google báo hết hạn mức dự án) · limit (kênh hết lượt tải lên trong ngày) – bỏ trống = chỉ đọc
 *   → { day, resetAt, total, quota, ch: {id: {n, name, last, limit}}, m: {máy: n}, days: {ngày: n}, recent: [...] }
 * Máy chủ không nhận khoá thật (chỉ mã băm – không đoán ngược được), mỗi khoá một Durable Object `YtQuota`, giữ 8 ngày.
 */
const KEY_RE = /^[0-9a-f]{64}$/;
const EVENTS = new Set(['ok', 'quota', 'limit']);
const KEEP_DAYS = 8;
const MAX_EVENTS_DAY = 2000;   // chống ghi rác
const MAX_RECENT = 50;

const jres = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' } });
const bearer = (req) => { const m = /^Bearer\s+(\S+)$/i.exec(req.headers.get('authorization') || ''); return m ? m[1].toLowerCase() : ''; };
const clip = (s, n) => String(s ?? '').replace(/[\u0000-\u001f]/g, ' ').trim().slice(0, n);

/** ngày theo giờ Thái Bình Dương (America/Los_Angeles) + thời điểm đặt lại kế tiếp (UTC ISO) */
export function ptDay(now = new Date()) {
  const f = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Los_Angeles', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23' });
  const p = Object.fromEntries(f.formatToParts(now).map((x) => [x.type, x.value]));
  const day = `${p.year}-${p.month}-${p.day}`;
  const passed = (+p.hour * 3600 + +p.minute * 60 + +p.second) * 1000 + now.getUTCMilliseconds();
  // 0h hôm sau (giờ PT) = now + (24h − đã qua); ngày đổi giờ (23 / 25 tiếng) lệch ≤ 1 giờ – đủ cho dòng "đặt lại lúc"
  const reset = new Date(now.getTime() - passed + 24 * 3600 * 1000);
  return { day, resetAt: reset.toISOString().replace(/\.\d{3}Z$/, 'Z') };
}

const BAD_KEYS = new Set(['__proto__', 'constructor', 'prototype', 'hasOwnProperty', 'toString', 'valueOf']);

export async function ytqRoute(req, env, p) {
  if (p !== '/api/v1/ytq') return null;
  if (req.method !== 'POST') return jres({ error: 'only POST' }, 405);
  const k = bearer(req);
  if (!KEY_RE.test(k)) return jres({ error: 'invalid key' }, 401);
  if (!env.YT_QUOTA) return jres({ error: 'not available' }, 503);
  // từ chối thân quá lớn TRƯỚC khi đọc (không nạp vài chục MB vào bộ nhớ)
  if (Number(req.headers.get('content-length') || 0) > 4096) return jres({ error: 'request too large' }, 413);
  const body = await req.text();
  if (body.length > 4096) return jres({ error: 'request too large' }, 413);
  const stub = env.YT_QUOTA.get(env.YT_QUOTA.idFromName(k));
  return stub.fetch('https://ytq/', { method: 'POST', body });
}

/** bộ đếm của một khoá (Durable Object, lưu bền) */
export class YtQuota {
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.mem = null;   // không có storage (kiểm thử) → giữ trong bộ nhớ
  }
  async load() {
    const s = this.state?.storage;
    return (s ? await s.get('st') : this.mem) || { days: {} };
  }
  async save(st) {
    const s = this.state?.storage;
    if (s) await s.put('st', st); else this.mem = st;
  }
  async fetch(req) {
    let b = {};
    try { b = JSON.parse((await req.text()) || '{}') || {}; } catch { return jres({ error: 'bad json' }, 400); }
    const now = this.env?.YTQ_NOW ? new Date(this.env.YTQ_NOW) : new Date();
    const { day, resetAt } = ptDay(now);
    const st = await this.load();
    const d = st.days[day] || (st.days[day] = { total: 0, events: 0, quota: '', ch: {}, m: {}, recent: [] });
    const ev = clip(b.ev, 10);
    if (EVENTS.has(ev) && d.events < MAX_EVENTS_DAY) {
      d.events++;
      const t = now.toISOString().replace(/\.\d{3}Z$/, 'Z');
      // khoá do máy khách gửi → không nhận tên thuộc tính của Object (__proto__, constructor…)
      const safeKey = (x) => (BAD_KEYS.has(x) ? '' : x);
      const chId = safeKey(clip(b.ch, 64)), m = safeKey(clip(b.m, 64)) || '?';
      const c = chId ? (Object.hasOwn(d.ch, chId) ? d.ch[chId] : (d.ch[chId] = { n: 0, name: '', last: '', limit: '' })) : null;
      if (c && b.chn) c.name = clip(b.chn, 100);
      if (ev === 'ok') {
        d.total++;
        d.m[m] = (Object.hasOwn(d.m, m) ? d.m[m] : 0) + 1;
        if (c) { c.n++; c.last = t; }
      } else if (ev === 'quota') d.quota = d.quota || t;
      else if (ev === 'limit' && c) c.limit = c.limit || t;
      d.recent.unshift({ t, ev, ch: chId, m, v: clip(b.v, 20) });
      d.recent.length = Math.min(d.recent.length, MAX_RECENT);
      // bỏ ngày cũ
      for (const k of Object.keys(st.days).sort().slice(0, -KEEP_DAYS)) delete st.days[k];
      await this.save(st);
    }
    const days = Object.fromEntries(Object.entries(st.days).map(([k, v]) => [k, v.total]));
    return jres({ day, resetAt, total: d.total, quota: d.quota, ch: d.ch, m: d.m, days, recent: d.recent });
  }
}
