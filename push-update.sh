#!/usr/bin/env bash
# 按需推送更新提示（不自动执行，用户给了下载链接再跑）
#
#   ./push-update.sh 1.30 53 "这次更新了什么"
#   ./push-update.sh 1.30 53 https://example.com/x.ipa "这次更新了什么"
#
# 下载链接默认固定用网盘分享页 https://pan.quark.cn/s/99af162ad542，
# 只有用户明确说换链接时才把新链接作为第 3 个参数传进来。
# 只改 iOS 自己的 update/version.json，安卓的 icar-update 完全不动。
set -euo pipefail
cd "$(dirname "$0")"

VER="${1:?用法: ./push-update.sh <版本> <build号> [下载链接] [说明]}"
BUILD="${2:?缺 build 号}"
DEFAULT_URL="https://pan.quark.cn/s/99af162ad542"
case "${3:-}" in
  http://*|https://*) URL="$3"; NOTE="${4:-}" ;;
  *) URL="$DEFAULT_URL"; NOTE="${3:-}" ;;
esac

python3 - "$VER" "$BUILD" "$URL" "$NOTE" <<'PY'
import json, sys
ver, build, url, note = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
p = 'update/version.json'
d = json.load(open(p))
d.update({'code': int(build), 'version': ver, 'url': url, 'note': note or d.get('note', '')})
json.dump(d, open(p, 'w'), ensure_ascii=False, indent=2)
open(p, 'a').write('\n')
print(json.dumps(d, ensure_ascii=False, indent=2))
PY

git add update/version.json
git commit -q -m "推送更新：v$VER ($BUILD)"
for i in 1 2 3; do
  if git push -q origin main || git -c http.version=HTTP/1.1 push -q origin main; then
    curl -s -m 20 "https://purge.jsdelivr.net/gh/mu12138/icar-ios@main/update/version.json" >/dev/null && \
      echo "== 已推送（jsDelivr 缓存已清） =="
    exit 0
  fi
  sleep 4
done
echo "push 失败，稍后重试一次即可（文件已改好并 commit）"; exit 1
