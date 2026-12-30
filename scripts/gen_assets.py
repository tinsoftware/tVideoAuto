#!/usr/bin/env python3
"""tVideoAuto – sinh tài nguyên nhúng vào exe (theo khuôn tFolderAudit).
- Biểu tượng Lucide (gói npm lucide-static) → PNG nhiều cỡ, nhiều màu.
- Logo tva-logo.svg → PNG 64/256 và tva.ico (16…256) cho exe.
- Danh sách tài nguyên cho lazres → assets/tva_assets.res
Cách chạy: scripts/build-assets.sh (tự tải lucide-static, cần python3 + cairosvg + pillow)."""
import os, re, sys, io
import cairosvg
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ASSETS = os.path.join(ROOT, 'assets')
OUT = os.path.join(ASSETS, 'gen')
LUCIDE = sys.argv[1]  # thư mục icons/ của lucide-static
os.makedirs(OUT, exist_ok=True)

COLORS = {'W': '#FFFFFF', 'D': '#334155', 'G': '#D99A00', 'R': '#DC2626', 'M': '#64748B', 'B': '#2563EB'}
SIZES = [16, 20, 24, 32, 40]
ICONS = {
    'W': 'image file-code info clipboard-paste download list-video radio folder-open square refresh-cw play file-text list-x plus pencil trash-2 power scan-search file-up file-down external-link copy check link x arrow-up arrow-down wand-sparkles file-plus folder-input save sliders-horizontal layout-list languages a-large-small cloud-download zap globe arrow-left arrow-right rotate-cw scissors book-open settings-2 square-play layers shuffle arrow-up-down key-round plug send calendar-clock clapperboard skip-back skip-forward chevron-left chevron-right split arrow-left-to-line arrow-right-to-line triangle-alert chart-column',
    'D': 'image unlink film sparkles file-video square-terminal file-code file-archive list-plus arrow-down-up info clipboard-paste download list-video radio folder-open square refresh-cw play file-text list-x plus pencil trash-2 power scan-search file-up file-down external-link copy check link x arrow-up arrow-down wand-sparkles file-plus folder-input save sliders-horizontal layout-list languages a-large-small cloud-download zap pause rotate-ccw toggle-right app-window globe arrow-left arrow-right rotate-cw scissors book-open settings-2 square-play layers key-round cloud-upload send wrench shuffle arrow-up-down layout-grid table-2 folder-tree calendar-days group text-cursor-input folder-output bot plug calendar-x calendar-clock clapperboard skip-back skip-forward chevron-left chevron-right split arrow-left-to-line arrow-right-to-line shopping-cart eraser badge-check ellipsis chart-column',
    'M': 'image chevron-down chevron-up minus plus list-video history calendar-clock library radio workflow wand-sparkles settings badge-check',
    'B': 'film sparkles scissors layers file-video code-xml check list-video history calendar-clock library radio workflow wand-sparkles settings settings-2 download key-round cloud-upload send wrench bot link badge-check',
    'R': 'trash-2 triangle-alert heart',
    'G': 'calendar-clock',
}

entries = []  # (file, resname)

def render_icon(name, ckey, size):
    svg = open(os.path.join(LUCIDE, name + '.svg'), encoding='utf-8').read()
    svg = svg.replace('stroke="currentColor"', 'stroke="%s"' % COLORS[ckey])
    # nét 2px ở cỡ 24 → giữ độ dày trực quan ổn ở 16
    if size <= 16:
        svg = re.sub(r'stroke-width="[\d.]+"', 'stroke-width="2.25"', svg)
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=size, output_height=size)
    res = 'I_%s_%s_%d' % (name.upper().replace('-', '_'), ckey, size)
    fn = os.path.join(OUT, res.lower() + '.png')
    open(fn, 'wb').write(png)
    entries.append((fn, res))

for ckey, names in ICONS.items():
    for n in names.split():
        for s in SIZES:
            render_icon(n, ckey, s)

logo = os.path.join(ASSETS, 'brand', 'tva-logo.svg')
for s in (32, 64, 128, 256):
    fn = os.path.join(OUT, 'logo_%d.png' % s)
    cairosvg.svg2png(url=logo, write_to=fn, output_width=s, output_height=s)
    entries.append((fn, 'LOGO_%d' % s))
# logo app cùng hệ sinh thái (ô giới thiệu ở thanh trạng thái) – bản gốc: repo tinsoftware/tFolderAudit
fn = os.path.join(OUT, 'tfa_logo_64.png')
cairosvg.svg2png(url=os.path.join(ASSETS, 'brand', 'tfa-logo.svg'), write_to=fn, output_width=64, output_height=64)
entries.append((fn, 'TFA_LOGO_64'))
# tNetKit – bản gốc: repo tinsoftware/tNetKit (assets/brand/tnk-logo.svg)
fn = os.path.join(OUT, 'tnk_logo_64.png')
cairosvg.svg2png(url=os.path.join(ASSETS, 'brand', 'tnk-logo.svg'), write_to=fn, output_width=64, output_height=64)
entries.append((fn, 'TNK_LOGO_64'))
# tCleanKit – bản gốc: repo tinsoftware/tFolderAudit (assets/brand/apps/tcleankit.svg)
fn = os.path.join(OUT, 'tck_logo_64.png')
cairosvg.svg2png(url=os.path.join(ASSETS, 'brand', 'tck-logo.svg'), write_to=fn, output_width=64, output_height=64)
entries.append((fn, 'TCK_LOGO_64'))
# tMediaKit – bản gốc: repo tinsoftware/tMediaKit (assets/brand/tmk-logo.svg)
fn = os.path.join(OUT, 'tmk_logo_64.png')
cairosvg.svg2png(url=os.path.join(ASSETS, 'brand', 'tmk-logo.svg'), write_to=fn, output_width=64, output_height=64)
entries.append((fn, 'TMK_LOGO_64'))
# icon exe: cỡ nhỏ dạng BMP 32-bit (tương thích mọi loader, kể cả LCL), 256 dạng PNG
def write_ico(path, src_svg, sizes):
    import io, struct
    frames = []
    for s in sizes:
        png = cairosvg.svg2png(url=src_svg, output_width=s, output_height=s)
        if s >= 256:
            frames.append((s, png))
            continue
        im = Image.open(io.BytesIO(png)).convert('RGBA')
        px = im.load()
        xor = bytearray()
        for y in range(s - 1, -1, -1):
            for x in range(s):
                r, g, b, a = px[x, y]
                xor += bytes((b, g, r, a))
        row = ((s + 31) // 32) * 4
        andm = bytes(row * s)
        hdr = struct.pack('<IiiHHIIiiII', 40, s, s * 2, 1, 32, 0, len(xor) + len(andm), 0, 0, 0, 0)
        frames.append((s, hdr + bytes(xor) + andm))
    out = struct.pack('<HHH', 0, 1, len(frames))
    off = 6 + 16 * len(frames)
    body = b''
    for s, data in frames:
        out += struct.pack('<BBBBHHII', s % 256, s % 256, 0, 0, 1, 32, len(data), off)
        off += len(data)
        body += data
    open(path, 'wb').write(out + body)

write_ico(os.path.join(ASSETS, 'brand', 'tva.ico'), logo, [16, 20, 24, 32, 40, 48, 64, 128, 256])
# Lazarus lấy icon exe từ <tên dự án>.ico cạnh tva.lpi (Icon Value="0") → chép ra gốc repo
import shutil
shutil.copyfile(os.path.join(ASSETS, 'brand', 'tva.ico'), os.path.join(ASSETS, '..', 'tva.ico'))
# icon .app macOS
im1024 = Image.open(__import__('io').BytesIO(cairosvg.svg2png(url=logo, output_width=1024, output_height=1024))).convert('RGBA')
im1024.save(os.path.join(ASSETS, 'brand', 'tva.icns'), sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)])

fonts = os.path.join(ASSETS, 'fonts')
for f, r in (('Exo2-Regular.ttf', 'FONT_EXO2_R'), ('Exo2-Bold.ttf', 'FONT_EXO2_B'),
             ('ChakraPetch-SemiBold.ttf', 'FONT_CHAKRA_SB'), ('ChakraPetch-Bold.ttf', 'FONT_CHAKRA_B')):
    entries.append((os.path.join(fonts, f), r))

with open(os.path.join(OUT, 'reslist.txt'), 'w') as fh:
    for fn, res in entries:
        fh.write('%s=%s\n' % (fn, res))
print(len(entries), 'tài nguyên')
