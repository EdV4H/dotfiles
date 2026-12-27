#!/usr/bin/env bash
# claude-desktop-setup がコンテナ (Ubuntu) の中で実行する。
set -euo pipefail

FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE
KEY=/usr/share/keyrings/claude-desktop-archive-keyring.asc

# ホームを共有しているので、 フォントのキャッシュを分けないと SteamOS 側の文字が化ける。
# フォントを触るパッケージより先に置く。
sudo mkdir -p /etc/fonts/conf.d
sudo tee /etc/fonts/conf.d/00-separate-cache.conf >/dev/null <<'XML'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig><cachedir prefix="xdg">fontconfig-claude</cachedir></fontconfig>
XML

apt() { sudo env DEBIAN_FRONTEND=noninteractive apt-get "$@"; }

apt update
apt install -y ca-certificates curl gnupg fontconfig fonts-noto-cjk fonts-noto-color-emoji

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSLo "$tmp/key.asc" https://downloads.claude.ai/claude-desktop/key.asc
got=$(gpg --homedir "$tmp" --show-keys --with-colons "$tmp/key.asc" | awk -F: '/^fpr:/ && !n++ { print $10 }')
if [ "$got" != "$FPR" ]; then
  echo "claude-desktop-setup: 署名鍵の fingerprint が公式と違うので中止 ($got)" >&2
  exit 1
fi
sudo install -m 644 "$tmp/key.asc" "$KEY"
echo "deb [arch=amd64,arm64 signed-by=$KEY] https://downloads.claude.ai/claude-desktop/apt/stable stable main" |
  sudo tee /etc/apt/sources.list.d/claude-desktop.list >/dev/null

apt update
apt install -y claude-desktop

# メニューのアイコンはホスト側から見える場所に要る。
icons="$HOME/.local/share/icons/hicolor"
cd /usr/share/icons/hicolor
find . -path '*/apps/claude-desktop.*' | while IFS= read -r f; do
  install -D -m 644 "$f" "$icons/$f"
done
