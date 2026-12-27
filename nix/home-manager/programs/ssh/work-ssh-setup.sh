#!/usr/bin/env bash
# `ssh work` の接続先をこの端末に登録する。
#
# このリポジトリは公開なので、 接続先のホスト名とユーザー名は commit せず、 この端末の
# ~/.ssh/config.d/work にだけ書く。 既存の ~/.ssh/config は先頭に Include を 1 行足すだけで、
# 中身は変えない。 何度実行してもよく、 2 回目以降は接続先の書き換えになる。
#
# usage: work-ssh-setup <user>@<host>
set -euo pipefail

target="${1:-}"
if [ "$#" -ne 1 ] || [[ ! "$target" =~ ^[A-Za-z0-9._-]+@[A-Za-z0-9._:-]+$ ]]; then
  echo "usage: work-ssh-setup <user>@<host>" >&2
  exit 64
fi

ssh_dir="$HOME/.ssh"
config="$ssh_dir/config"
include="Include ~/.ssh/config.d/work"

umask 077
mkdir -p "$ssh_dir/config.d"

cat >"$ssh_dir/config.d/work" <<EOF
# work-ssh-setup が生成。 接続先を変えるときは work-ssh-setup をもう一度実行する。
Host work
  HostName ${target#*@}
  User ${target%%@*}
  ServerAliveInterval 30
EOF

# Include は Host ブロックの中に入ると効く範囲が狭まるので、 必ず先頭に置く。
if [ ! -e "$config" ]; then
  printf '%s\n' "$include" >"$config"
elif ! grep -qxF "$include" "$config"; then
  tmp="$(mktemp "$ssh_dir/config.XXXXXX")"
  trap 'rm -f "$tmp"' EXIT
  { printf '%s\n\n' "$include"; cat "$config"; } >"$tmp"
  cp "$config" "$config.before-work"
  # mv だと config が symlink のときにリンクを壊すので、 中身だけ入れ替える。
  cat "$tmp" >"$config"
fi

echo "work-ssh-setup: 完了。 ssh work でつながる。"
