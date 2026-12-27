# SteamOS 用。 Mac 用は default.nix、 手順は docs/nix/steamos-setup.md。
#
# default.nix を import せずに別ファイルにしているのは、 あちらが会社の Mac 専用のもの
# (launchd から呼ぶ自動化スクリプト、 社内 repo 向けの zellij レイアウト、 gws / gcloud / awscli 等)
# を多く含むため。 ここには個人機に入っても困らないものだけを列挙する。
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
{
  # mise は nixpkgs 版のまま使う。 overlays/mise-rustls.nix は macOS の native-tls と
  # Netskope 対策なので Linux では不要で、 入れると手元で Rust のビルドが走る。
  nixpkgs.config.allowUnfree = true;

  # NixOS 以外の Linux 向けの調整 (locale、 XDG_DATA_DIRS、 nix.sh の読み込み等)。
  targets.genericLinux.enable = true;
  # GUI アプリは Flatpak / distrobox で入れるので GPU ドライバの設定 (sudo が要る) は不要。
  targets.genericLinux.gpu.enable = false;

  home = {
    inherit username;
    homeDirectory = "/home/${username}";

    stateVersion = "25.05";

    packages = with pkgs; [
      git
      gh
      curl
      jq
      ripgrep
      coreutils
      lazygit
      claude-code
      fzf
      zoxide
      eza
      bat
      fd
      direnv
      uv
      zellij
      hackgen-nf-font
    ];

    sessionPath = [
      "$HOME/.local/bin"
      # nix コマンド本体。 /etc 側のシェル設定が OS 更新で消えても届くようにしておく。
      "/nix/var/nix/profiles/default/bin"
    ];
  };

  fonts.fontconfig.enable = true;

  programs.home-manager.enable = true;

  programs.mise = {
    enable = true;
    enableZshIntegration = true;
    globalConfig.tools.node = "latest";
  };

  programs.zsh = import ./programs/zsh/default.nix {
    inherit pkgs config;
  };

  programs.neovim = import ./programs/neovim/default.nix {
    inherit pkgs;
  };

  xdg.configFile."nvim/init.lua".source = ./programs/neovim/config/init.lua;
  xdg.configFile."nvim/lua" = {
    source = ./programs/neovim/config/lua;
    recursive = true;
  };

  home.file.".local/bin/wt" = {
    source = ./programs/git/wt.sh;
    executable = true;
  };

  # 仕事の Mac への ssh とポート転送。 このリポジトリは公開なので接続先はここに書かず、
  # work-ssh-setup で端末側に登録する。 programs.ssh は ~/.ssh/config を丸ごと置き換えるので使わない。
  home.file.".local/bin/work-ssh-setup" = {
    source = ./programs/ssh/work-ssh-setup.sh;
    executable = true;
  };
  home.file.".local/bin/work-port" = {
    source = ./programs/ssh/work-port.sh;
    executable = true;
  };

  # Flathub のアプリ。 ここに書いたものだけを管理し、 Discover で入れたものには触らない。
  services.flatpak = {
    enable = true;
    packages = [
      "com.google.Chrome"
      "com.discordapp.Discord"
    ];
  };

  # Claude Desktop は Flathub に無いので distrobox に入れる。 初回と更新は claude-desktop-setup。
  home.file.".local/bin/claude-desktop-setup" = {
    source = ./programs/claude-desktop/steamos-setup.sh;
    executable = true;
  };
  home.file.".local/bin/claude-desktop-launch" = {
    source = ./programs/claude-desktop/steamos-launch.sh;
    executable = true;
  };
  # コンテナから /nix の中は見えないので、 symlink ではなく実体を置く。
  home.activation.claudeDesktopContainerScript = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -D -m 755 ${./programs/claude-desktop/steamos-container.sh} \
      "$HOME/.local/share/claude-desktop-setup/container.sh"
  '';
  # アプリが claude:// の受け手として com.anthropic.Claude.desktop を登録するので、 名前を合わせる。
  # 違う名前だとブラウザからサインインの結果が戻ってこない。
  xdg.desktopEntries."com.anthropic.Claude" = {
    name = "Claude";
    exec = "${config.home.homeDirectory}/.local/bin/claude-desktop-launch %U";
    icon = "claude-desktop";
    categories = [ "Utility" ];
    mimeType = [ "x-scheme-handler/claude" ];
  };

  # デスクトップモードのタイル配置 (KWin スクリプト)。 置くだけでは動かず、 `tiling on` で有効にする。
  # KPackage は実体がフォルダの外にあるファイルを読まないので、 recursive にせずフォルダごと
  # symlink する。 /nix がマウントされていないときは読み込まれず、 普通の KDE に戻るだけ。
  xdg.dataFile."kwin/scripts/krohnkite".source =
    "${pkgs.kdePackages.krohnkite}/share/kwin/scripts/krohnkite";
  home.file.".local/bin/tiling" = {
    source = ./programs/krohnkite/steamos-tiling.sh;
    executable = true;
  };

  # Konsole から nix の zsh を使うためのプロファイル。 ログインシェルは変えない
  # (/nix がマウントされていないときにログインできなくなるのを避けるため)。
  # Konsole の 設定 > プロファイル で "dotfiles" を既定にして使う。
  xdg.dataFile."konsole/dotfiles.profile".text = ''
    [Appearance]
    Font=HackGen Console NF,12

    [General]
    Command=${config.home.profileDirectory}/bin/zsh
    Name=dotfiles
    Parent=FALLBACK/
  '';
}
