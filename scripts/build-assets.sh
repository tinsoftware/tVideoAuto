#!/usr/bin/env bash
# tVideoAuto – dựng assets/tva_assets.res (biểu tượng Lucide, logo, phông) bằng lazres.
# Cần: python3 (cairosvg, pillow), npm, lazres (đi kèm Lazarus).
set -euo pipefail
cd "$(dirname "$0")/.."
TMP=$(mktemp -d)
( cd "$TMP" && npm pack lucide-static@1.86.0 --silent >/dev/null && tar xzf lucide-static-*.tgz )
python3 scripts/gen_assets.py "$TMP/package/icons"
rm -f assets/tva_assets.res
# lazres nhận tham số "file=TÊN"; chạy theo lô để tránh dòng lệnh quá dài
xargs -a assets/gen/reslist.txt lazres assets/tva_assets.res >/dev/null
rm -rf "$TMP"
ls -la assets/tva_assets.res
