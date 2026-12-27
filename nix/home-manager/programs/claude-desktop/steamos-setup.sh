#!/usr/bin/env bash
# Claude Desktop (Linux 版) を SteamOS に入れる / 更新する。
#
# 公式の配布は Ubuntu / Debian 用の apt リポジトリだけなので、 distrobox の Ubuntu コンテナに入れる。
# 何度実行してもよく、 2 回目以降は更新になる。
# https://code.claude.com/docs/en/desktop-linux
set -euo pipefail

NAME=claude
IMAGE=docker.io/library/ubuntu:26.04

if [ "$(id -u)" = 0 ]; then
  echo "claude-desktop-setup: root では実行しない" >&2
  exit 1
fi
if ! command -v distrobox >/dev/null || ! command -v podman >/dev/null; then
  echo "claude-desktop-setup: distrobox / podman が見つからない" >&2
  exit 69
fi

if ! podman container exists "$NAME"; then
  distrobox create --yes --no-entry --name "$NAME" --image "$IMAGE"
fi

# distrobox が作る「コンテナに入る」項目は、 メニューで Claude 本体と紛らわしいので消す。
rm -f "$HOME/.local/share/applications/$NAME.desktop"

distrobox enter --name "$NAME" -- bash "$HOME/.local/share/claude-desktop-setup/container.sh"

echo "claude-desktop-setup: 完了。 アプリメニューの Claude から起動できる。"
