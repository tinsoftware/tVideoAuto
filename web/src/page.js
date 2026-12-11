// tVideoAuto web – trang chính (vi: "/", en: "/en"). Dựng sẵn trên Worker, script nội tuyến nhỏ gọi /api/v1/resolve.
import { ic } from './icons.js';

export const INTRO_URL = 'https://tinsoftware.net/app/tvideoauto';
export const INTRO_URL_EN = 'https://tinsoftware.net/en/app/tvideoauto';

export const T = {
  vi: {
    lang: 'vi',
    title: 'tVideoAuto • Tải video TikTok, Facebook, X – ảnh bìa YouTube',
    desc: 'Tải video TikTok, Facebook, X (Twitter) công khai và ảnh bìa YouTube về điện thoại / máy tính – bản web miễn phí của tVideoAuto. Video YouTube Full HD, Instagram, Threads, ghi livestream: dùng bản máy tính.',
    sub: 'Bản web',
    h1: 'Tải video TikTok, Facebook, X',
    lead: 'Dán link video công khai – tự nhận nền tảng và lấy thông tin ngay. File MP4 giữ nguyên như bản gốc (TikTok giữ watermark như nút Tải của TikTok). Link YouTube: tải ảnh bìa.',
    ph: 'Dán link TikTok, Facebook, X, YouTube…',
    saveImg: 'TẢI ẢNH BÌA',
    hd: 'TẢI MP4 HD',
    ytNote: 'Video YouTube (Full HD / 4K) tải bằng bản máy tính.',
    found: 'Nhận ra link',
    part: 'Video',
    paste: 'Dán',
    go: 'TẢI',
    busy: 'Đang lấy thông tin…',
    save: 'TẢI MP4',
    by: 'Kênh',
    len: 'Thời lượng',
    langBtn: 'English',
    theme: 'Sáng / tối',
    about: 'Giới thiệu tVideoAuto',
    deskH: 'Cần nhiều hơn? Dùng bản máy tính',
    desk: [
      'Video YouTube Full HD / 4K, Instagram, Threads, Facebook riêng tư / nhóm và hàng nghìn trang khác',
      'Tự ghi livestream TikTok, tự tải video mới của kênh theo dõi',
      'Xử lý video (cắt 9:16, đổi tốc độ, ghép logo…) và đăng lên YouTube, Facebook…',
    ],
    deskBtn: 'TẢI BẢN MÁY TÍNH',
    deskNote: 'Windows – miễn phí, đang thử nghiệm',
    privacy: 'Chính sách riêng tư',
    terms: 'Điều khoản',
    noStore: 'Bản web không lưu link bạn dán và không lưu file trên máy chủ.',
    rights: 'Chỉ tải, ghi và đăng lại nội dung bạn sở hữu hoặc được chủ sở hữu cho phép. Bạn chịu trách nhiệm tuân thủ điều khoản của từng nền tảng và luật bản quyền.',
    err: {
      empty: 'Hãy dán link video.',
      badurl: 'Link chưa đúng – dán link video TikTok, Facebook, YouTube hoặc bài đăng X có video.',
      desktop: 'Nền tảng này (Instagram, Threads…) cần đăng nhập hoặc chặn tải từ máy chủ – hãy tải bằng bản máy tính.',
      fblogin: 'Facebook yêu cầu đăng nhập mới xem được video này (riêng tư, trong nhóm, hoặc Facebook đang chặn máy chủ) – hãy tải bằng bản máy tính.',
      novideo: 'Bài đăng này không có video.',
      notfound: 'Không tìm thấy video – có thể đã bị xóa hoặc link sai.',
      private: 'Video riêng tư hoặc giới hạn – bản web không tải được.',
      photo: 'Bài ảnh (photo mode) chưa hỗ trợ – hãy dùng bản máy tính.',
      nodownload: 'Tác giả đã tắt tải xuống video này.',
      blocked: 'Nền tảng chưa trả thông tin cho máy chủ – thử lại sau ít phút hoặc dùng bản máy tính.',
      busy: 'Đang có nhiều yêu cầu – thử lại sau ít phút.',
      upstream: 'Không kết nối được nền tảng – thử lại sau.',
      net: 'Mất kết nối – kiểm tra mạng rồi thử lại.',
    },
  },
  en: {
    lang: 'en',
    title: 'tVideoAuto • TikTok, Facebook & X video downloader – YouTube thumbnails',
    desc: 'Download public TikTok, Facebook and X (Twitter) videos and YouTube thumbnails to your phone or computer – the free web version of tVideoAuto. For YouTube videos in Full HD, Instagram, Threads and livestream recording use the desktop app.',
    sub: 'Web',
    h1: 'Download TikTok, Facebook & X videos',
    lead: 'Paste a public video link – the platform is detected and the video info appears right away. The MP4 is the original file (TikTok keeps the watermark, like TikTok’s own Download button). YouTube links: download the thumbnail.',
    ph: 'Paste a TikTok, Facebook, X or YouTube link…',
    saveImg: 'DOWNLOAD THUMBNAIL',
    hd: 'DOWNLOAD MP4 HD',
    ytNote: 'YouTube videos (Full HD / 4K) download with the desktop app.',
    found: 'Link detected',
    part: 'Video',
    paste: 'Paste',
    go: 'DOWNLOAD',
    busy: 'Getting video info…',
    save: 'DOWNLOAD MP4',
    by: 'Channel',
    len: 'Duration',
    langBtn: 'Tiếng Việt',
    theme: 'Light / dark',
    about: 'About tVideoAuto',
    deskH: 'Need more? Use the desktop app',
    desk: [
      'YouTube videos in Full HD / 4K, Instagram, Threads, private / group Facebook videos and thousands of other sites',
      'Record TikTok livestreams automatically, download new videos from watched channels',
      'Process videos (9:16 crop, speed, logo…) and publish to YouTube, Facebook…',
    ],
    deskBtn: 'GET THE DESKTOP APP',
    deskNote: 'Windows – free, in beta',
    privacy: 'Privacy policy',
    terms: 'Terms',
    noStore: 'The web version does not keep the links you paste or store files on the server.',
    rights: 'Only download, record and re-publish content you own or are authorized by the owner to use. You are responsible for following each platform’s terms and copyright law.',
    err: {
      empty: 'Please paste a video link.',
      badurl: 'That link doesn’t look right – paste a TikTok, Facebook or YouTube video link, or an X post with a video.',
      desktop: 'This platform (Instagram, Threads…) needs a login or blocks server downloads – use the desktop app.',
      fblogin: 'Facebook requires a login to view this video (private, in a group, or Facebook is blocking our server) – use the desktop app.',
      novideo: 'This post has no video.',
      notfound: 'Video not found – it may have been removed or the link is wrong.',
      private: 'This video is private or restricted – the web version can’t download it.',
      photo: 'Photo posts aren’t supported yet – use the desktop app.',
      nodownload: 'The creator has turned off downloads for this video.',
      blocked: 'The platform didn’t return the video info to our server – try again in a few minutes or use the desktop app.',
      busy: 'Too many requests right now – try again in a few minutes.',
      upstream: 'Couldn’t reach the platform – try again later.',
      net: 'Connection lost – check your network and try again.',
    },
  },
};

const esc = (x) => String(x).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

const CSS = `:root{--c:#2563eb;--btn:#2563eb;--bg:#f6f8fb;--card:#fff;--ink:#0f172a;--muted:#5b6474;--line:#dfe5ee;--ok:#3E8C66;--warn:#b45309;--err:#c81e1e;--t:#F87171;--brand:#3d9bff;color-scheme:light}
:root[data-theme=dark]{--c:#60a5fa;--btn:#2563eb;--bg:#0b1220;--card:#121a2b;--ink:#e6ecf5;--muted:#9aa6b8;--line:#243049;--ok:#5fbf8f;--warn:#f59e0b;--err:#f87171;--t:#FDE047;color-scheme:dark}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 "Exo 2",system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
h1,h2,.brand,.btn{font-family:"Chakra Petch","Exo 2",system-ui,sans-serif}a{color:var(--c)}
.ic{width:18px;height:18px;flex:none;vertical-align:-3px}
header{display:flex;align-items:center;gap:10px;max-width:880px;margin:0 auto;padding:14px 16px}
.brand{display:flex;align-items:center;gap:10px;text-decoration:none;color:var(--ink);font-weight:700;font-size:22px;line-height:1}
.brand img{width:38px;height:38px}.brand b{color:var(--t)}.brand i{font-style:normal;color:var(--brand)}.brand small{display:block;font:500 12px "Exo 2",sans-serif;color:var(--muted);margin-top:3px}
.eco-ics{display:flex;gap:6px;margin-left:auto}.eco-ic{display:inline-grid;place-items:center;width:34px;height:34px;border-radius:999px;border:1px solid var(--line);background:var(--card);color:var(--ink);text-decoration:none;cursor:pointer;padding:0}.eco-ic:hover{border-color:var(--c)}
main{max-width:880px;margin:0 auto;padding:8px 16px 32px}
h1{font-size:30px;margin:18px 0 6px}.lead{color:var(--muted);margin:0 0 18px}
.box{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:16px}
form{display:flex;gap:8px;flex-wrap:wrap}.in{flex:1 1 320px;display:flex;border:1px solid var(--line);border-radius:12px;background:var(--bg);min-width:0}
.in:focus-within{border-color:var(--c);box-shadow:0 0 0 3px color-mix(in srgb,var(--c) 22%,transparent)}
input{flex:1;min-width:0;border:0;background:transparent;color:var(--ink);font:inherit;padding:12px 14px;outline:0}
.btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;border:1px solid var(--line);border-radius:12px;padding:11px 16px;font-weight:700;font-size:15px;letter-spacing:.3px;background:var(--card);color:var(--ink);cursor:pointer;text-decoration:none}
.btn.pri{background:var(--btn);border-color:var(--btn);color:#fff}.btn.pri:hover{filter:brightness(1.08)}.btn:disabled{opacity:.6;cursor:wait}
.btn.ghost{border:0;background:transparent;color:var(--muted);padding:8px 12px}
.msg{margin:12px 2px 0;display:none;gap:8px;align-items:flex-start}.msg.on{display:flex}.msg.err{color:var(--err)}.msg.busy{color:var(--muted)}.msg.ok{color:var(--ok)}
.spin{animation:sp 1s linear infinite}@keyframes sp{to{transform:rotate(360deg)}}
.res{display:none;margin-top:16px;gap:16px;align-items:flex-start}.res.on{display:flex}
.res img{width:132px;aspect-ratio:9/16;object-fit:cover;border-radius:12px;background:var(--line);flex:none}
.res img.wide{aspect-ratio:16/9;width:240px}#rn{margin:10px 0 0}#rn:empty{display:none}.res h2{font-size:17px;margin:0 0 6px;word-break:break-word}.meta{color:var(--muted);font-size:14px;display:flex;gap:14px;flex-wrap:wrap;margin-bottom:12px}
.desk{margin-top:22px}.desk h2{font-size:19px;margin:0 0 8px;display:flex;gap:8px;align-items:center}.desk ul{margin:0 0 14px;padding-left:20px;color:var(--muted)}
.row{display:flex;gap:12px;align-items:center;flex-wrap:wrap}.note{color:var(--muted);font-size:13px}
.rights{color:var(--warn);font-size:13px;margin:18px 2px 0;display:flex;gap:8px}
footer{max-width:880px;margin:0 auto;padding:16px;border-top:1px solid var(--line);color:var(--muted);font-size:13px;text-align:center}footer a{color:var(--muted)}
@media (max-width:560px){h1{font-size:24px}.desk h2{font-size:17px}.brand{font-size:19px}.res img{width:96px}.res{flex-wrap:wrap}.res>div{flex:1 1 150px;min-width:0}.res img.wide{width:100%}.btn.pri[type=submit]{flex:1 1 100%}}`;

export function renderPage(lang) {
  const t = T[lang] || T.vi;
  const other = lang === 'en' ? '/' : '/en';
  const intro = lang === 'en' ? INTRO_URL_EN : INTRO_URL;
  const canon = 'https://tvideoauto.tinsoftware.net' + (lang === 'en' ? '/en' : '/');
  const cfg = JSON.stringify({ lang: t.lang, busy: t.busy, err: t.err, save: t.save, part: t.part, found: t.found, saveImg: t.saveImg, hd: t.hd, ytNote: t.ytNote }).replace(/</g, '\\u003c');
  return `<!doctype html>
<html lang="${t.lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(t.title)}</title><meta name="description" content="${esc(t.desc)}">
<link rel="canonical" href="${canon}"><link rel="alternate" hreflang="vi" href="https://tvideoauto.tinsoftware.net/"><link rel="alternate" hreflang="en" href="https://tvideoauto.tinsoftware.net/en">
<meta property="og:title" content="${esc(t.title)}"><meta property="og:description" content="${esc(t.desc)}"><meta property="og:url" content="${canon}">
<link rel="icon" href="/favicon.svg" type="image/svg+xml"><link rel="preload" href="/fonts/exo2-lat.woff2" as="font" type="font/woff2" crossorigin><link rel="preload" href="/fonts/exo2-vi.woff2" as="font" type="font/woff2" crossorigin><link rel="stylesheet" href="/fonts/eco.css">
<script>try{var m=localStorage.getItem('tva-theme')||(matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light');document.documentElement.dataset.theme=m}catch(e){}</script>
<style>${CSS}</style></head><body>
<header><a class="brand" href="${lang === 'en' ? '/en' : '/'}"><img src="/favicon.svg" alt=""><span><b>t</b><i>VideoAuto</i><small>${esc(t.sub)}</small></span></a>
<nav class="eco-ics"><a class="eco-ic" href="${other}" title="${esc(t.langBtn)}" aria-label="${esc(t.langBtn)}">${ic('languages')}</a><button class="eco-ic" id="th" type="button" title="${esc(t.theme)}" aria-label="${esc(t.theme)}">${ic('sun')}</button><a class="eco-ic" href="${intro}" title="${esc(t.about)}" aria-label="${esc(t.about)}">${ic('info')}</a></nav></header>
<main><h1>${esc(t.h1)}</h1><p class="lead">${esc(t.lead)}</p>
<section class="box"><form id="f" autocomplete="off"><div class="in"><input id="u" name="url" type="url" inputmode="url" placeholder="${esc(t.ph)}" aria-label="${esc(t.ph)}"><button class="btn ghost" id="pa" type="button">${ic('clipboard-paste')}<span>${esc(t.paste)}</span></button></div>
<button class="btn pri" id="go" type="submit">${ic('download')}<span>${esc(t.go)}</span></button></form>
<p class="msg" id="m" role="status"></p>
<div class="res" id="r"><img id="rc" alt="" referrerpolicy="no-referrer"><div><h2 id="rt"></h2><div class="meta"><span>${ic('user')} <span id="ra"></span></span><span>${ic('clock')} <span id="rd"></span></span></div>
<div class="row" id="rs"></div><p class="note" id="rn"></p></div></div></section>
<p class="rights">${ic('shield-check')}<span>${esc(t.rights)} ${esc(t.noStore)}</span></p>
<section class="box desk"><h2>${ic('laptop')}${esc(t.deskH)}</h2><ul>${t.desk.map((x) => '<li>' + esc(x) + '</li>').join('')}</ul>
<div class="row"><a class="btn pri" href="${intro}">${ic('download')}<span>${esc(t.deskBtn)}</span></a><span class="note">${esc(t.deskNote)}</span></div></section></main>
<footer><a href="https://tinsoftware.net">tinsoftware</a> · <a href="/privacy">${esc(t.privacy)}</a> · <a href="/terms">${esc(t.terms)}</a></footer>
<script>(()=>{const C=${cfg},$=s=>document.getElementById(s),f=$('f'),u=$('u'),m=$('m'),r=$('r'),go=$('go');
const SUN=${JSON.stringify(ic('sun'))},MOON=${JSON.stringify(ic('moon'))},WARN=${JSON.stringify(ic('triangle-alert'))},LOAD=${JSON.stringify(ic('loader-circle', 'ic spin'))},DL=${JSON.stringify(ic('download'))};
const th=$('th'),setTh=()=>{th.innerHTML=document.documentElement.dataset.theme==='dark'?MOON:SUN};setTh();
th.onclick=()=>{const d=document.documentElement,n=d.dataset.theme==='dark'?'light':'dark';d.dataset.theme=n;try{localStorage.setItem('tva-theme',n)}catch(e){}setTh()};
const say=(k,txt)=>{m.className='msg on '+k;m.innerHTML=(k==='busy'?LOAD:k==='ok'?'':WARN)+'<span></span>';m.lastChild.textContent=txt};
const PL=[[/^(?:www\\.|m\\.|vt\\.|vm\\.)?tiktok\\.com$/i,'TikTok'],[/^(?:www\\.|mobile\\.)?(?:x|twitter)\\.com$/i,'X (Twitter)'],[/(?:^|\\.)(?:youtube\\.com|youtu\\.be)$/i,'YouTube'],[/(?:^|\\.)(?:facebook\\.com|fb\\.watch)$/i,'Facebook'],[/(?:^|\\.)instagram\\.com$/i,'Instagram'],[/(?:^|\\.)threads\\.(?:net|com)$/i,'Threads']];
const pick=s=>{const mm=String(s).match(/https?:\\/\\/[^\\s<>"']+/i);return mm?mm[0].replace(/[),.;!?]+$/,''):''};
const plat=s=>{try{const h=new URL(s).hostname;for(const [re,n] of PL)if(re.test(h))return n}catch(e){}return ''};
let last='';const auto=()=>{const l=pick(u.value);if(l&&l!==last&&plat(l)){u.value=l;f.requestSubmit()}};
u.addEventListener('paste',()=>setTimeout(auto,0));u.addEventListener('input',()=>{if(u.value.length>12)auto()});
const fmt=s=>{s=Math.round(s||0);return Math.floor(s/60)+':'+String(s%60).padStart(2,'0')};
$('pa').onclick=async()=>{try{u.value=(await navigator.clipboard.readText()).trim();auto()}catch(e){u.focus()}};
const sp=new URLSearchParams(location.search),q=sp.get('url'),qe=sp.get('e');if(q)u.value=q;if(qe&&C.err[qe])say('err',C.err[qe]);
f.onsubmit=async e=>{e.preventDefault();r.classList.remove('on');const url=pick(u.value)||u.value.trim();if(!url){say('err',C.err.empty);return}last=url;
go.disabled=true;say('busy',C.busy);
try{const res=await fetch('/api/v1/resolve',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({url,lang:C.lang})});const j=await res.json();
if(!j.ok){say('err',C.err[j.code]||C.err.upstream);return}
const pn=plat(url);if(pn)say('ok',C.found+': '+pn);else m.className='msg';$('rt').textContent=j.title||j.id;$('ra').textContent=j.author?(j.author+(j.handle?' (@'+j.handle+')':'')):'';$('rd').textContent=fmt(j.duration);
const c=$('rc');c.className=j.platform==='yt'?'wide':'';if(j.cover){c.src=j.cover;c.style.display=''}else c.style.display='none';$('rn').textContent=j.platform==='yt'?C.ytNote:'';$('rd').parentNode.style.display=j.duration?'':'none';const rs=$('rs');rs.innerHTML='';(j.files||[]).forEach((x,i)=>{const a=document.createElement('a');a.className='btn pri';a.href=x.url;a.innerHTML=DL+'<span></span>';a.lastChild.textContent=x.kind==='image'?C.saveImg:j.files.length>1?C.part+' '+(i+1)+(x.duration?' · '+fmt(x.duration):''):x.hd?C.hd:C.save;rs.appendChild(a)});r.classList.add('on')}
catch(err){say('err',C.err.net)}finally{go.disabled=false}};if(q)f.requestSubmit()})();</script>
</body></html>`;
}
