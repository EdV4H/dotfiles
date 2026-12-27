#!/usr/bin/env bash
# SteamOS のデスクトップモード (KDE Plasma) のタイル配置を入り切りする。
#
# タイル配置は KWin スクリプトの Krohnkite が行い、 本体は home-manager が
# ~/.local/share/kwin/scripts/krohnkite に置く。 KDE の設定ファイルは KDE 自身も書き換えるので
# home-manager では管理せず、 ここから必要なキーだけを kwriteconfig6 で書く。
#
# usage: tiling on [--force] | off | gap <外側> <間> | status
set -euo pipefail

usage() {
  echo "usage: tiling on [--force] | off | gap <外側> <間> | status" >&2
  exit 64
}

# "<Krohnkite のアクション>|<キー>|<KDE の設定画面に出る名前>"
# キーは Mac の Amethyst に合わせている (mod1 = Option+Shift、 mod2 = Ctrl+Option+Shift)。
# KWin は記号のとき Shift を外して判定するので、 Alt+Shift+, は Alt+< と書く。
#
# none は Krohnkite の初期値を消すもの。 初期値は Meta+L (画面ロック) や Meta+D
# (デスクトップを表示)、 Meta+T (タイルの編集) など KDE の標準キーと重なる。
shortcuts() {
  cat <<'KEYS'
KrohnkiteFocusPrev|Alt+Shift+J|Krohnkite: Focus Previous
KrohnkiteFocusNext|Alt+Shift+K|Krohnkite: Focus Next
KrohnkiteShiftUp|Ctrl+Alt+Shift+J|Krohnkite: Move Up/Prev
KrohnkiteShiftDown|Ctrl+Alt+Shift+K|Krohnkite: Move Down/Next
KrohnkiteSetMaster|Alt+Shift+Return|Krohnkite: Set master
KrohnkiteShrinkWidth|Alt+Shift+H|Krohnkite: Shrink Width
KrohnkitegrowWidth|Alt+Shift+L|Krohnkite: Grow Width
KrohnkiteIncrease|Alt+<|Krohnkite: Increase
KrohnkiteDecrease|Alt+>|Krohnkite: Decrease
KrohnkiteNextLayout|Alt+Shift+Space|Krohnkite: Next Layout
KrohnkitePreviousLayout|Ctrl+Alt+Shift+Space|Krohnkite: Previous Layout
KrohnkiteTileLayout|Alt+Shift+A|Krohnkite: Select Layout - Tile
KrohnkiteMonocleLayout|Alt+Shift+D|Krohnkite: Select Layout - Monocle
KrohnkiteColumnsLayout|Alt+Shift+F|Krohnkite: Select Layout - Columns
KrohnkiteRotate|Alt+Shift+S|Krohnkite: Rotate
KrohnkiteToggleFloat|Alt+Shift+T|Krohnkite: Toggle Float
KrohnkiteFloatAll|Ctrl+Alt+Shift+T|Krohnkite: Toggle Float All
KrohnkiteFocusLeft|none|Krohnkite: Focus Left
KrohnkiteFocusRight|none|Krohnkite: Focus Right
KrohnkiteFocusDown|none|Krohnkite: Focus Down
KrohnkiteFocusUp|none|Krohnkite: Focus Up
KrohnkiteShiftLeft|none|Krohnkite: Move Left
KrohnkiteShiftRight|none|Krohnkite: Move Right
KrohnkiteGrowHeight|none|Krohnkite: Grow Height
KrohnkiteShrinkHeight|none|Krohnkite: Shrink Height
KrohnkiteRotatePart|none|Krohnkite: Rotate Part
KEYS
}

# "<設定名>|<値>"
settings() {
  # Amethyst と同じく、 Tile / 全画面 / 列 だけを切り替えの対象にする。
  local layout
  for layout in threeColumn spiral quarter stacked spread floating stair binaryTree cascade; do
    echo "${layout}LayoutEnabled|false"
  done
  # 余白 (px)。 Mac の Amethyst と同じで、 画面の端だけ空けてウィンドウの間は詰める。
  local side
  for side in Left Right Top Bottom; do
    echo "screenGap${side}|15"
  done
  echo "screenGapBetween|0"
  # Steam 本体と Steam から起動したゲームには触らない。 [ ] は部分一致。
  echo "ignoreClass|steam,[steam_app_],gamescope"
  # Steam のオンスクリーンキーボード。 本体とクラスが違っても外れるようにしておく。
  echo "ignoreTitle|Steam Input On-screen Keyboard,Steam Keyboard"
}

# 前後の入れ替えを、 方向ではなく Amethyst と同じ並び順で行う。
shortcut_conf=$'MoveUpSC:ma=SwapUp\nMoveDownSC:ma=SwapDown'

read_key() { kreadconfig6 --file "$1" --group "$2" --key "$3"; }

# 既に値があれば残す。 KDE の設定画面で変えたものを次の `tiling on` で戻さないため。
write_key() {
  if [ "$force" = 0 ] && [ -n "$(read_key "$1" "$2" "$3")" ]; then
    kept=$((kept + 1))
    return
  fi
  kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"
}

require_kde() {
  local cmd
  for cmd in kreadconfig6 kwriteconfig6; do
    if ! command -v "$cmd" >/dev/null; then
      echo "tiling: $cmd が見つからない。 SteamOS のデスクトップモードで実行する。" >&2
      exit 69
    fi
  done
}

script_dir="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/scripts/krohnkite"
force=0
kept=0

turn_on() {
  if [ ! -e "$script_dir/metadata.json" ]; then
    echo "tiling: Krohnkite が無い。 先に nix run .#update を実行する。" >&2
    exit 69
  fi

  local name key label value
  while IFS='|' read -r name key label; do
    write_key kglobalshortcutsrc kwin "$name" "$key,none,$label"
  done < <(shortcuts)
  while IFS='|' read -r name value; do
    write_key kwinrc Script-krohnkite "$name" "$value"
  done < <(settings)
  write_key kwinrc Script-krohnkite shortcutConf "$shortcut_conf"

  kwriteconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled --type bool true

  if [ "$kept" -gt 0 ]; then
    echo "tiling: 設定済みの $kept 件は変えなかった (初期値に戻すなら tiling on --force)。"
  fi
  # キーは KWin の起動時にしか読まれず、 動作中の KWin に消されることもあるので、 すぐ入り直す。
  echo "tiling: 有効にした。 他の設定を変える前に、 ログアウトして入り直すと効く。"
}

reload_kwin() {
  busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null 2>&1
}

set_gap() {
  local side
  for side in Left Right Top Bottom; do
    kwriteconfig6 --file kwinrc --group Script-krohnkite --key "screenGap$side" "$1"
  done
  kwriteconfig6 --file kwinrc --group Script-krohnkite --key screenGapBetween "$2"
  if reload_kwin; then
    echo "tiling: 余白を 外側 $1 / 間 $2 にした。"
  else
    echo "tiling: 余白を 外側 $1 / 間 $2 にした。 ログアウトして入り直すと効く。"
  fi
}

turn_off() {
  kwriteconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled --type bool false
  if reload_kwin; then
    echo "tiling: 無効にした。"
  else
    echo "tiling: 無効にした。 ログアウトして入り直すと効く。"
  fi
}

show_status() {
  local name key label current changed=0
  echo "Plasma:    $(plasmashell --version 2>/dev/null || echo 不明)"
  echo "セッション: ${XDG_SESSION_TYPE:-不明}"
  if [ -e "$script_dir/metadata.json" ]; then
    echo "Krohnkite: あり"
  else
    echo "Krohnkite: なし (nix run .#update を実行する)"
  fi
  echo "有効:      $(kreadconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled --default false)"
  echo "余白:      外側 $(kreadconfig6 --file kwinrc --group Script-krohnkite --key screenGapLeft --default 0) / 間 $(kreadconfig6 --file kwinrc --group Script-krohnkite --key screenGapBetween --default 0)"
  while IFS='|' read -r name key label; do
    current="$(read_key kglobalshortcutsrc kwin "$name")"
    if [ "${current%%,*}" != "$key" ]; then
      echo "キー違い:  $label = ${current%%,*} (dotfiles では $key)"
      changed=$((changed + 1))
    fi
  done < <(shortcuts)
  if [ "$changed" = 0 ]; then
    echo "キー:      dotfiles のとおり"
  fi
}

case "${1:-}" in
  on)
    case "${2:-}" in
      "") ;;
      --force) force=1 ;;
      *) usage ;;
    esac
    [ "$#" -le 2 ] || usage
    require_kde
    turn_on
    ;;
  off)
    [ "$#" = 1 ] || usage
    require_kde
    turn_off
    ;;
  gap)
    [ "$#" = 3 ] && [[ "$2" =~ ^[0-9]{1,3}$ && "$3" =~ ^[0-9]{1,3}$ ]] || usage
    require_kde
    set_gap "$2" "$3"
    ;;
  status)
    [ "$#" = 1 ] || usage
    require_kde
    show_status
    ;;
  *) usage ;;
esac
