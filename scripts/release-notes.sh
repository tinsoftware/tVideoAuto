#!/usr/bin/env bash
# Ghi chú phát hành "Có gì mới" từ tiêu đề commit kể từ thẻ v* trước → stdout (markdown).
# CI (bước GitHub Release) ghi vào Release của kho mã nguồn + tVideoAuto-releases và tVideoAuto-update.json;
# app hiện trong khung "Có bản mới" (tva_dialogs.UpdateDialog). Cần checkout fetch-depth: 0.
# Commit chỉ sửa bản web (web/) không vào ghi chú bản máy tính.
# Mốc so sánh: bản cuối đã có trên tVideoAuto-releases (tham số 2, CI truyền) – lần phát hành hỏng giữa chừng thì
# thay đổi của nó vẫn gộp vào lần sau; không có / không tìm thấy thẻ đó → thẻ v* gần nhất.
# Dùng: scripts/release-notes.sh <thẻ mới, VD v1.0.13> [thẻ của bản phát hành trước]
set -euo pipefail
tag="${1:?thẻ mới}"
prev="${2:-}"
if [ -z "$prev" ] || ! git rev-parse -q --verify "refs/tags/$prev" >/dev/null || [ "$prev" = "$tag" ]; then
  prev="$(git describe --tags --abbrev=0 --match 'v*' HEAD 2>/dev/null || true)"
  [ "$prev" = "$tag" ] && prev="$(git describe --tags --abbrev=0 --match 'v*' HEAD^ 2>/dev/null || true)"
fi
range="${prev:+$prev..}HEAD"
max=40
mapfile -t lines < <(git log "$range" --no-merges --format='%s' -- . ':!web' ':!.claude' ':!CLAUDE.md' ':!docs/gd2-web.md' |
  grep -viE '^(merge|gộp |revert "|wip\b|bump|\[skip ci\])' | awk '!seen[$0]++' || true)
echo "## Có gì mới trong tVideoAuto $tag"
echo
if [ "${#lines[@]}" -eq 0 ]; then
  echo "- Sửa lỗi nhỏ và cải thiện độ ổn định."
else
  for ((i = 0; i < ${#lines[@]} && i < max; i++)); do echo "- ${lines[$i]}"; done
  [ "${#lines[@]}" -gt "$max" ] && echo "- … và $(( ${#lines[@]} - max )) thay đổi khác."
fi
echo
echo "---"
echo "Bản Windows 64-bit portable: giải nén, chạy tVideoAuto.exe; lần đầu app tự tải yt-dlp + ffmpeg."
exit 0
