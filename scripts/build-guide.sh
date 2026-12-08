#!/usr/bin/env bash
# tVideoAuto – dựng Hướng dẫn sử dụng nhúng trong app: docs/*.md → assets/guide/*.html → assets/tva_guide.res (lazres).
# Sửa docs/huong-dan-su-dung.md / docs/user-guide.md / docs/huong-dan-youtube.md xong chạy lại script này rồi commit.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/gen_guide.py
rm -f assets/tva_guide.res
xargs -a assets/guide/reslist.txt lazres assets/tva_guide.res >/dev/null
ls -la assets/tva_guide.res
