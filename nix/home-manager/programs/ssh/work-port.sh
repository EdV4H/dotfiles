#!/usr/bin/env bash
# 仕事の Mac に ssh しつつ、 Mac の開発サーバーをこの端末の localhost で開けるようにする。
# exit で抜けると転送も止まる。 接続先は work-ssh-setup で登録しておく。
#
# usage: work-port <port>...
#   work-port 3000          http://localhost:3000 → Mac の 3000
#   work-port 3000 5173     複数まとめて
#   work-port 13000:3000    手元の 3000 が使用中のとき、 手元だけ 13000 にする
set -euo pipefail

usage() {
  echo "usage: work-port <port | 手元のport:Macのport>..." >&2
  exit 64
}

[ "$#" -gt 0 ] || usage

args=()
urls=()
for spec in "$@"; do
  [[ "$spec" =~ ^[0-9]+(:[0-9]+)?$ ]] || usage
  args+=(-L "${spec%%:*}:localhost:${spec##*:}")
  urls+=("http://localhost:${spec%%:*}")
done

echo "work-port: つながったらブラウザで開く: ${urls[*]}"
# 手元のポートが使用中なら、 転送なしでつながったままにせず失敗させる。
exec ssh -o ExitOnForwardFailure=yes "${args[@]}" work
