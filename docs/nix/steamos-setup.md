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
| WezTerm | Homebrew cask | × Konsole を使う |
| GUI アプリ / macOS 設定 / launchd の自動化 | ○ | × |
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
