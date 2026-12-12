/**
 * Quản trị bản web từ tVietCalendar › Quản trị › tVideoAuto › Thiết lập (cfg.sites.tva – GET /api/site?id=tva → { basic }):
 * tiêu đề & mô tả trang chủ, từ khoá, ảnh chia sẻ, noindex, Disallow thêm, ads.txt, mã chèn (head / body / chân trang),
 * sơ đồ trang (bỏ / thêm đường dẫn), **khu vực chèn** `zones` { top, mid, foot, css, js } đã dựng sẵn (như bản web tFolderAudit –
 * top: dưới phần giới thiệu · mid: dưới ô dán link, trên Nền tảng hỗ trợ · foot: trước chân trang; dấu <!--z:…--> trong page.js).
 * Chép theo tinsoftware.net `src/basic.js`. `basic` rỗng / API lỗi → trang giữ nguyên.
 */
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
export const SITE_API = 'https://tvietcalendar.tinsoftware.net/api/site?id=tva';
const TTL = 60_000;
let cache = { at: 0, basic: {}, zones: null, loading: null };

/** Cấu hình quản trị (nhớ 60 s trong Worker). API: env.TVA_SITE_API, mặc định SITE_API khi chạy thật (có env.ASSETS); '' = tắt */
export async function getBasic(env = {}) {
  const api = env.TVA_SITE_API ?? (env.ASSETS ? SITE_API : '');
  if (!api) return {};
  if (Date.now() - cache.at < TTL && cache.api === api) return cache.basic;
  if (!cache.loading) {
    cache.loading = (async () => {
      let b = cache.api === api ? cache.basic : {}, z = cache.api === api ? cache.zones : null;
      try {
        const r = await fetch(api, { headers: { 'User-Agent': 'tVideoAuto-web/1.0', Accept: 'application/json' }, signal: AbortSignal.timeout(3000) });
        if (r.ok) { const j = await r.json(); b = j && typeof j.basic === 'object' && j.basic ? j.basic : {}; z = j && typeof j.zones === 'object' && j.zones ? j.zones : null; }
        else if (r.status === 404) { b = {}; z = null; }
      } catch (e) { console.log('site config', String(e?.message || e)); }
      cache = { at: Date.now(), api, basic: b, zones: z, loading: null };
      return b;
    })();
  }
  return cache.loading;
}
/** Khu vực chèn đã dựng (cùng lần đọc với getBasic) */
export async function getZones(env = {}) { await getBasic(env); return cache.zones; }
export const resetBasic = () => { cache = { at: 0, basic: {}, zones: null, loading: null }; };

const ZONES = ['top', 'mid', 'foot'];
/** Thay dấu <!--z:top|mid|foot--> bằng khối đã dựng; có khối thì gắn css (trước </head>) + js (trước </body>) một lần */
export function zonesWith(h, z) {
  if (!h.includes('<!--z:')) return h;
  let any = false;
  for (const k of ZONES) h = h.replace(`<!--z:${k}-->`, () => { const v = z && typeof z[k] === 'string' ? z[k] : ''; if (v) any = true; return v ? `<div class="zone zone-${k}">${v}</div>` : ''; });
  if (!any) return h;
  if (z.css) h = h.replace('</head>', () => `<style>${z.css}</style></head>`);
  if (z.js) h = h.replace(/<\/body>(?![\s\S]*<\/body>)/, () => `<script>${z.js}</script></body>`);
  return h;
}

/** Host https:// xuất hiện trong mã chèn (src/href) – mở CSP đúng các host này */
export function codeHosts(code) {
  const out = new Set();
  for (const m of String(code || '').matchAll(/\b(?:src|href)\s*=\s*["']?(https:\/\/[a-z0-9.-]+\.[a-z]{2,})(?:[/:"'\s>]|$)/gi)) out.add(m[1].toLowerCase());
  return [...out].slice(0, 20);
}
/** CSP thêm host của mã chèn (script-src đã có 'unsafe-inline' → không cần nonce) */
export function cspWith(csp, b, z = null) {
  const list = codeHosts([b?.headCode, b?.bodyCode, b?.footCode, z?.top, z?.mid, z?.foot].filter(Boolean).join('\n'));
  // Google AdSense: mã chèn chỉ ghi pagead2.googlesyndication.com nhưng quảng cáo còn tải khung / kiểm tra chất lượng từ các host này
  if (list.some((h) => h.endsWith('googlesyndication.com'))) list.push('https://*.googlesyndication.com', 'https://googleads.g.doubleclick.net', 'https://*.doubleclick.net', 'https://*.adtrafficquality.google', 'https://www.google.com', 'https://*.google.com', 'https://*.google.com.vn', 'https://*.gstatic.com', 'https://*.googleadservices.com', 'https://*.googletagservices.com', 'https://*.googleapis.com');
  const hosts = [...new Set(list)].join(' ');
  if (!hosts) return csp;
  let out = csp.split(';').map((d) => {
    const t = d.trim(); if (!t) return '';
    const n = t.split(/\s+/)[0];
    return n === 'script-src' || n === 'img-src' || n === 'frame-src' || n === 'connect-src' ? `${t} ${hosts}` : t;
  }).filter(Boolean).join('; ');
  if (!/(^|;)\s*frame-src/.test(out)) out += `; frame-src ${hosts}`;
  if (!/(^|;)\s*connect-src/.test(out)) out += `; connect-src 'self' ${hosts}`;
  return out;
}

const ROBOTS = (site) => `User-agent: *\nAllow: /\nDisallow: /api/\n\nSitemap: ${site}/sitemap.xml\n`;
export function robotsTxt(b, site) {
  if (b?.noindex) return 'User-agent: *\nDisallow: /\n';
  let r = ROBOTS(site);
  if (Array.isArray(b?.robots) && b.robots.length) r = r.replace('Disallow: /api/\n', `Disallow: /api/\n${b.robots.map((p) => `Disallow: ${String(p).replace(/\s+/g, '')}`).join('\n')}\n`);
  return r;
}

const dropPath = (p, off) => off.some((o) => p === o || p.startsWith(o.endsWith('/') ? o : o + '/') || (o.endsWith('*') && p.startsWith(o.slice(0, -1))));
export function sitemapWith(x, b, site) {
  if (!b || !Object.keys(b).length) return x;
  const off = Array.isArray(b.smOff) ? b.smOff : [];
  if (b.noindex) x = x.replace(/<url>[\s\S]*?<\/url>/g, '');
  else if (off.length) x = x.replace(/<url>[\s\S]*?<\/url>/g, (u) => { const loc = /<loc>([^<]+)<\/loc>/.exec(u)?.[1] ?? ''; try { return dropPath(new URL(loc).pathname, off) ? '' : u; } catch { return u; } });
  if (!b.noindex && Array.isArray(b.smAdd) && b.smAdd.length) x = x.replace('</urlset>', `${b.smAdd.map((p) => `<url><loc>${esc(site + p)}</loc><changefreq>weekly</changefreq></url>`).join('')}</urlset>`);
  return x;
}

/** Áp `basic` lên một trang HTML; home = trang chủ tiếng Việt (tiêu đề / mô tả SEO chỉ áp ở đây) */
export function htmlWith(h, b, home) {
  if (!b || typeof b !== 'object' || !Object.keys(b).length) return h;
  if (home && b.seoTitle) h = h.replace(/<title>[\s\S]*?<\/title>/, `<title>${esc(b.seoTitle)}</title>`).replace(/<meta property="og:title" content="[^"]*">/, `<meta property="og:title" content="${esc(b.seoTitle)}">`);
  if (home && b.seoDesc) h = h.replace(/<meta name="description" content="[^"]*">/, `<meta name="description" content="${esc(b.seoDesc)}">`).replace(/<meta property="og:description" content="[^"]*">/, `<meta property="og:description" content="${esc(b.seoDesc)}">`);
  if (b.noindex) h = h.replace(/<meta name="robots" content="[^"]*">/, '<meta name="robots" content="noindex, nofollow">');
  const meta = [];
  if (b.keywords) { if (/<meta name="keywords"/.test(h)) h = h.replace(/<meta name="keywords" content="[^"]*">/, `<meta name="keywords" content="${esc(b.keywords)}">`); else meta.push(`<meta name="keywords" content="${esc(b.keywords)}">`); }
  if (b.ogImage) { const img = String(b.ogImage).startsWith('/') ? `https://tvietcalendar.tinsoftware.net${b.ogImage}` : b.ogImage; h = h.replace(/<meta property="og:image" content="[^"]*">/, `<meta property="og:image" content="${esc(img)}">`).replace(/<meta property="og:image:width"[^>]*>|<meta property="og:image:height"[^>]*>/g, ''); }
  const head = meta.join('') + (b.headCode || '');
  if (head) h = h.replace('</head>', () => `${head}</head>`);
  if (b.bodyCode) h = h.replace(/<body[^>]*>/, (m) => m + b.bodyCode);
  if (b.footCode) h = h.replace(/<\/body>(?![\s\S]*<\/body>)/, () => `${b.footCode}</body>`);
  return h;
}
