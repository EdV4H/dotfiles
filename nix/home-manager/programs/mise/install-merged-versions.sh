#!/usr/bin/env bash
set -uo pipefail

# launchd から 1 時間おきに叩かれる。~/Projects/wevox 以下の各リポジトリについて、
# デフォルトブランチ (origin/develop など。マージ済み = レビュー済み) の mise.toml と
# package.json の devEngines が指す版を `mise install` しておく。
#
# なぜ: Claude Code のサンドボックスは mise install を通さない (情シス方針。Claude が
# mise.toml を書き換えれば任意のツールを入れられてしまうため)。そのため pnpm などの版が
# Renovate で上がるたびに、lefthook の pre-commit が足りない版を入れようとして止まり、
# 人がターミナルで mise install を打つ必要があった。
#
# 安全のための決まり:
#   - 読むのは `git show origin/<default>:<file>` だけ。worktree・作業ツリー・
#     ローカルブランチの中身は読まない (Claude が書き換えたファイルからは入れない)
#   - 取り出したファイルは一時ディレクトリに置き、そこで mise install する
#   - このスクリプト自体は Claude のサンドボックスの外 (自分の launchd) で動く

export PATH=$HOME/.local/share/mise/shims:/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:$HOME/.nix-profile/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export HOME=/Users/yusukemaruyama

# 対象。この下の 1 階層目にある git リポジトリ (worktree は除く) を見る。
ROOTS=(
  "$HOME/Projects/wevox"
)

# デフォルトブランチから取り出すファイル。mise が版を読むもの。
VERSION_FILES=(mise.toml .mise.toml .tool-versions package.json .node-version .nvmrc)

LOG_FILE="/tmp/mise-install-merged.log"
log() { echo "$(date '+%Y-%m-%dT%H:%M:%S') $*" >> "$LOG_FILE"; }

LOCK_DIR="$HOME/.cache/mise-install-merged/lock"
mkdir -p "$(dirname "$LOCK_DIR")"
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  if [ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin +120 2>/dev/null)" ]; then
    log "=== stale lock を除去して続行 ==="
    rm -rf "$LOCK_DIR" && mkdir "$LOCK_DIR"
  else
    log "=== Skipped: 前回の実行がまだ走っている (lock あり) ==="
    exit 0
  fi
fi
WORK="$(mktemp -d)"
trap 'rm -rf "$LOCK_DIR" "$WORK"' EXIT

if ! command -v mise >/dev/null 2>&1; then
  log "ERROR: mise が見つからない"
  exit 1
fi

log "=== Starting mise-install-merged ==="

for root in "${ROOTS[@]}"; do
  [ -d "$root" ] || continue
  for repo in "$root"/*/; do
    repo="${repo%/}"
    # 通常の clone だけ (.git がディレクトリ)。linked worktree (.git がファイル) は飛ばす
    [ -d "$repo/.git" ] || continue
    name="$(basename "$repo")"

    # デフォルトブランチ (origin/HEAD が無ければ develop → main の順に探す)
    ref="$(git -C "$repo" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
    if [ -z "$ref" ]; then
      for b in develop main master; do
        if git -C "$repo" show-ref --verify --quiet "refs/remotes/origin/$b"; then ref="origin/$b"; break; fi
      done
    fi
    [ -n "$ref" ] || { log "$name: デフォルトブランチが分からないので飛ばす"; continue; }

    if ! git -C "$repo" fetch --quiet origin "${ref#origin/}" 2>>"$LOG_FILE"; then
      log "$name: fetch に失敗。手元の $ref のまま続ける"
    fi

    dir="$WORK/$name"
    mkdir -p "$dir"
    found=false
    for f in "${VERSION_FILES[@]}"; do
      if git -C "$repo" cat-file -e "$ref:$f" 2>/dev/null; then
        git -C "$repo" show "$ref:$f" > "$dir/$f"
        case "$f" in mise.toml | .mise.toml | .tool-versions) found=true ;; esac
      fi
    done
    # mise の設定が無いリポジトリは対象外
    $found || continue

    # 取り出したファイルだけを信頼して入れる
    if (cd "$dir" && MISE_TRUSTED_CONFIG_PATHS="$dir" MISE_YES=1 mise install >>"$LOG_FILE" 2>&1); then
      log "$name: OK ($ref)"
    else
      log "$name: mise install に失敗 ($ref)。$LOG_FILE を見てください"
    fi
  done
done

log "=== Done ==="
