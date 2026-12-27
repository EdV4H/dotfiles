#!/usr/bin/env bash
# distrobox の中の Claude Desktop を起動する (アプリメニューと claude:// リンクから呼ばれる)。
set -euo pipefail

if ! podman container exists claude; then
  kdialog --error "Claude Desktop が未設定です。 Konsole で claude-desktop-setup を実行してください。"
  exit 69
fi

# サインインの保存に KWallet を使う。 コンテナの中からは起動できないので先に立ち上げておく。
busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus \
  StartServiceByName su org.kde.kwalletd6 0 >/dev/null 2>&1 || true

exec distrobox enter --name claude -- claude-desktop --password-store=kwallet6 "$@"
