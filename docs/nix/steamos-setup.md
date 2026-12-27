# SteamOS で使う

SteamOS はそのままに、 Nix と standalone home-manager でシェル / CLI 環境だけを載せる。
ルートファイルシステムには触らないので、 `steamos-readonly disable` や pacman は使わない。

```
flake.nix
├── homeConfigurations.myHomeConfig   Mac    → nix/home-manager/default.nix
├── darwinConfigurations.*            Mac    → nix/nix-darwin/default.nix
└── homeConfigurations.steamos        SteamOS → nix/home-manager/steamos.nix
                                                 └ zsh / neovim / wt は Mac と共有
```

> [!NOTE]
> Mac 上では評価 (`nix eval`) までしか確かめられない。 実機での動作は未確認。

## 初回セットアップ

デスクトップモードの Konsole で行う。

```bash
# 1. sudo 用のパスワードを決める (SteamOS は初期状態で未設定)
passwd

# 2. Nix を入れる (NixOS 公式インストーラーの Steam Deck 用プランナー)
curl -sSfL https://channels.nixos.org/nix-latest/nix-installer | sh -s -- install steam-deck --enable-flakes
```

途中で sudo のパスワードを聞かれる (入力中の文字は表示されない)。

> [!WARNING]
> Mac で使っている Determinate Nix Installer は SteamOS では使えない。
> v3.26.0 は読み取り専用の `/usr/local/bin` に `determinate-nixd` を書こうとして失敗する。

一度再起動してから:

```bash
# 3. clone して適用する (git が無くてもよいように nix 経由で呼ぶ)
nix run nixpkgs#git -- clone https://github.com/EdV4H/dotfiles ~/dotfiles
cd ~/dotfiles
nix run .#update
```

既にある `~/.zshrc` 等は `*.backup` に退避される。

4. Konsole の 設定 > プロファイル で `dotfiles` を既定にする。 これで Konsole が nix の zsh で開く。

ログインシェルは `chsh` で変えない。 `/nix` がマウントされていないとログインできなくなるため。

ユーザー名が `deck` でない、 または CPU が ARM の機種 (Steam Frame 等) では、
先に `flake.nix` の `steamos` の `username` / `system` を書き換える。

## デスクトップアプリ

| アプリ | 入れ方 | 書く場所 |
|---|---|---|
| Chrome / Discord など Flathub にあるもの | `nix run .#update` で自動 | `steamos.nix` の `services.flatpak.packages` |
| Claude Desktop | `claude-desktop-setup` を実行 | `programs/claude-desktop/` |

Flathub のアプリは update のあと裏でダウンロードされる。 進み具合は次で見る。

```bash
systemctl --user status flatpak-managed-install.service
```

動いていなければ `systemctl --user start flatpak-managed-install.service` で始める。

一覧から消したアプリは次の update で消える。 Discover で入れたものには触らない。
Discover で入れてあったアプリを一覧に足すと二重に入るので、 元のほうを消す (設定やログインは残る)。

```bash
flatpak uninstall --system com.google.Chrome
```

### Claude Desktop

公式の Linux 版 (beta) は Ubuntu / Debian 用だけなので、 distrobox の Ubuntu コンテナで動かす。
SteamOS は Anthropic の公式サポート対象外。

```bash
claude-desktop-setup
```

Linux 版は自動更新されないので、 更新するときも同じコマンドを実行する。
サインインを保存するため、 KDE ウォレットを有効にしておく。

サインインにはブラウザを使う。 Discover が開いてしまうときは、 既定のブラウザを決める。

```bash
xdg-mime default com.google.Chrome.desktop x-scheme-handler/http x-scheme-handler/https text/html
```

## ウィンドウをタイル配置にする

デスクトップモードの KDE Plasma はそのままで、 KWin スクリプトの [Krohnkite](https://codeberg.org/anametologin/Krohnkite) を足す。
ゲームモードには影響しない。

```bash
nix run .#update   # Krohnkite 本体と tiling コマンドが入る
tiling on          # このあとログアウトして入り直す
```

| したいこと | コマンド |
|---|---|
| やめる (普通の KDE に戻る) | `tiling off` |
| 余白を変える (px。 すぐ効く) | `tiling gap 15 0` (画面の端 / ウィンドウの間) |
| 状態と、 変わっているキーを見る | `tiling status` |
| キーと設定を dotfiles の値に戻す | `tiling on --force` のあと入り直す |

キーは Mac の Amethyst に合わせてある。 `Alt+Shift` が Mac の `Option+Shift` にあたる。

| キー | 動き |
|---|---|
| `Alt+Shift` + `J` / `K` | 前 / 次のウィンドウに移る |
| `Ctrl+Alt+Shift` + `J` / `K` | 前 / 次のウィンドウと入れ替える |
| `Alt+Shift+Return` | メインの位置に置く |
| `Alt+Shift` + `H` / `L` | 境目を左 / 右に動かす |
| `Alt+Shift` + `,` / `.` | メインに置く数を増やす / 減らす |
| `Alt+Shift+Space` | 次のレイアウト (`Ctrl` も押すと前) |
| `Alt+Shift` + `A` / `D` / `F` | Tile / 全画面 / 列 |
| `Alt+Shift+S` | Tile を 90 度回す (Amethyst の Wide の代わり) |
| `Alt+Shift+T` | このウィンドウだけ浮かせる (`Ctrl` も押すと全部) |

- 余白の初期値は Mac の Amethyst と同じで、 画面の端が 15、 ウィンドウの間が 0。
- Steam 本体、 Steam のゲーム、 オンスクリーンキーボードはタイルにしない。
- Krohnkite の初期キー (`Meta+L` など) は KDE の標準キーと重なるので外してある。
- キーは システム設定 > キーボード > ショートカット の KWin で変えられる。 変えたものは `tiling on` では戻らない。
- KDE の設定ファイルは home-manager で管理していない。 `tiling` が必要な項目だけを書く。

## 仕事の Mac に ssh する

同じ LAN にある Mac のシェルと開発サーバーを、 SteamOS 側から使う。
Mac 側は システム設定 > 一般 > 共有 の「リモートログイン」がオンになっていること。

```bash
# 初回だけ。 接続先はこの端末の ~/.ssh/config.d/work に書かれ、 リポジトリには入らない
work-ssh-setup <Macのユーザー名>@<Macのホスト名>.local
```

| したいこと | コマンド |
|---|---|
| シェルを使う | `ssh work` |
| 開発サーバーの画面を見る | `work-port 3000` → ブラウザで `http://localhost:3000` |
| 複数のポートを開く (画面と API など) | `work-port 3000 5173` |
| 手元の 3000 が使用中 | `work-port 13000:3000` → `http://localhost:13000` |

`work-port` は Mac のシェルも開く。 `exit` で抜けると転送も止まる。
ポートは開発サーバーごとに違うので固定していない。 起動時に表示された番号を渡す。

接続先を変えるときは `work-ssh-setup` をもう一度実行する。
既存の `~/.ssh/config` は先頭に `Include` が 1 行足されるだけで、 元の内容は `~/.ssh/config.before-work` に残る。

## 日々の更新

```bash
cd ~/dotfiles
git pull
nix run .#update
```

SteamOS 側の `update` は `flake.lock` を更新しない。 版を上げるのは Mac 側で行い、 commit されたものを使う。

## SteamOS のアップデート後

`/nix` と `/home` は残る。 `/etc` は許可リスト (`/etc/atomic-update.conf.d/`) に載ったものだけが残り、
Nix 関連の分はインストーラーが登録する。

`nix` が動かなくなったら、 まず次を見る。

```bash
systemctl status nix.mount nix-daemon.socket
```

## Mac との違い

| | Mac | SteamOS |
|---|---|---|
| zsh / neovim / `wt` / 基本の CLI | ○ | ○ (共有) |
| mise (node) | ○ rustls 版を自前ビルド | ○ nixpkgs 版 |
| HackGen フォント | nix-darwin | home-manager |
| タイル配置 | Amethyst (Homebrew cask) | Krohnkite (`tiling on`) |
| WezTerm | Homebrew cask | × Konsole を使う |
| GUI アプリ | Homebrew cask | Flatpak / distrobox |
| macOS 設定 / launchd の自動化 | ○ | × |
| Claude Code 本体 | ○ | ○ |
| Claude Code の hooks / skills / 自動化スクリプト | ○ | × |
| zellij 本体 | ○ | ○ |
| zellij のレイアウト / `zj` | ○ | × (Mac のパスに依存) |
| gcloud / awscli / gws / mysql / gh-review-watcher | ○ | × (仕事用) |

足したいものは `nix/home-manager/steamos.nix` の `home.packages` に書く。

## 参考

- [NixOS 公式の nix-installer](https://github.com/NixOS/nix-installer)
- [steam-deck プランナーの実装](https://github.com/NixOS/nix-installer/blob/main/src/planner/steam_deck.rs)
- [SteamOS の更新後も /etc の設定を残す仕組み](https://blogs.igalia.com/berto/?p=954)
