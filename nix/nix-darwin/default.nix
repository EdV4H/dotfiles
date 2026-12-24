{ lib, pkgs, ... }:
{
  # 新 PC は Determinate Systems の Nix installer を使っているので、 nix-darwin が
  # Nix を管理しようとすると衝突する。 nix.enable = false にして Determinate に任せる。
  # TODO: 旧 PC (classic nix-darwin) と新 PC (Determinate) で出し分け
  # 現状旧 PC でもこれが false になり、 nix.optimise.automatic / max-jobs は効かないが、
  # 実害は小さい。 必要なら home-manager の nix.settings 側で代替する。
  nix.enable = false;

  system = {
    primaryUser = "yusukemaruyama";
    stateVersion = 6;
    defaults = {
      NSGlobalDomain.AppleShowAllExtensions = true;
      finder = {
        AppleShowAllFiles = true;
        AppleShowAllExtensions = true;
      };
      dock = {
        autohide = true;
        show-recents = false;
        orientation = "left";
      };
    };
  };

  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = true;
      cleanup = "uninstall";
      # `brew bundle install --cleanup` が `--force` 要求するようになった
      # (Homebrew CLI 仕様変更) ので、 確認なしで cleanup を走らせる。
      extraFlags = [ "--force-cleanup" ];
    };
    brews = [
      "goenv"
    ];
    casks = [
      "docker-desktop"
      "wezterm@nightly"
      "raycast"
      "figma"
      "logi-options+"
      "amethyst"
      "thebrowsercompany-dia"
      "firefox"
      "nani"
      "amazon-workspaces"
      "claude"
      "codexbar"
      "rive"
    ];
  };

  launchd.user.agents.nix-auto-update = {
    serviceConfig = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''
          export PATH=/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/usr/bin:/bin:/usr/sbin:/sbin
          cd /Users/yusukemaruyama/dotfiles
          echo "$(date): Starting nix auto update..." >> /tmp/nix-auto-update.log
          nix flake update >> /tmp/nix-auto-update.log 2>&1
          /Users/yusukemaruyama/.nix-profile/bin/home-manager switch --flake .#myHomeConfig >> /tmp/nix-auto-update.log 2>&1
          sudo /run/current-system/sw/bin/darwin-rebuild switch --flake .#ATR-LAP-OSX-YUSUKE-MARUYAMA >> /tmp/nix-auto-update.log 2>&1
          echo "$(date): Update complete." >> /tmp/nix-auto-update.log
        ''
      ];
      StartCalendarInterval = [
        {
          Hour = 9;
          Minute = 0;
        }
      ];
      StandardOutPath = "/tmp/nix-auto-update.out.log";
      StandardErrorPath = "/tmp/nix-auto-update.err.log";
    };
  };

  launchd.user.agents.daily-report = {
    serviceConfig = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''
          /Users/yusukemaruyama/.local/bin/daily-report
        ''
      ];
      StartCalendarInterval = [
        {
          Hour = 3;
          Minute = 0;
        }
      ];
      StandardOutPath = "/tmp/daily-report.out.log";
      StandardErrorPath = "/tmp/daily-report.err.log";
    };
  };

  launchd.user.agents.pr-conflict-check = {
    serviceConfig = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''
          /Users/yusukemaruyama/.local/bin/pr-conflict-check
        ''
      ];
      StartCalendarInterval = [
        {
          Hour = 8;
          Minute = 30;
        }
      ];
      # ログイン時にも一度実行。8:30 にPCがスリープ等で起動を逃しても、
      # 起動後の最初のログインで取り戻せる。スクリプト側で
      # ~/.cache/pr-conflict-check/last-run-date を見て同日二重実行は抑止する。
      RunAtLoad = true;
      StandardOutPath = "/tmp/pr-conflict-check.out.log";
      StandardErrorPath = "/tmp/pr-conflict-check.err.log";
    };
  };

  # Renovate PR を数時間おきに自動処理 (rebase→CI待ち→auto-approve→merge、
  # 落ちたら自動修正、直らなければ issue 化)。対象 repo は
  # renovate-scheduled.sh の REPOS 配列で管理。多重起動は script 側の lock で抑止。
  launchd.user.agents.renovate-scheduled = {
    serviceConfig = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''
          /Users/yusukemaruyama/.local/bin/renovate-scheduled
        ''
      ];
      # 3時間ごと。1回のパスが長引いても launchd は多重起動しない
      # (前回が動作中なら次の発火は待たされる)。script 側 lock で二重も防止。
      StartInterval = 10800;
      StandardOutPath = "/tmp/renovate-scheduled.out.log";
      StandardErrorPath = "/tmp/renovate-scheduled.err.log";
    };
  };

  # ~/Projects/wevox 以下のリポジトリについて、デフォルトブランチ (マージ済み) の
  # mise.toml / devEngines の版を mise install しておく。Claude Code のサンドボックスは
  # mise install を通さない (情シス方針) ので、Renovate で pnpm などが上がっても
  # lefthook の pre-commit が止まらないよう、サンドボックスの外で先に入れておく。
  # worktree やブランチの中身は読まない (mise-install-merged の先頭のコメント)。
  launchd.user.agents.mise-install-merged = {
    serviceConfig = {
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''
          /Users/yusukemaruyama/.local/bin/mise-install-merged
        ''
      ];
      StartInterval = 3600;
      RunAtLoad = true;
      StandardOutPath = "/tmp/mise-install-merged.out.log";
      StandardErrorPath = "/tmp/mise-install-merged.err.log";
    };
  };

  # 2026-10: eMudhra (emSign) の中間 CA 8 本の秘密鍵が漏えいした件の対策。
  # Mozilla は NSS 3.131.1 で emSign ECC Root CA - G3 / ECC Root CA - C3 / Root CA - C1 を
  # 外した (G1 は残す判断。 certifi 2026.10.23 も同じ)。 nixpkgs の cacert が
  # それより古いとき (flake.lock が古い・ nixpkgs を pin した等) だけ自前で除外する。
  # cacert はバンドルに無い名前を blacklist に入れるとビルドが落ちるので、 3.131.1 以降では空にする。
  security.pki.caCertificateBlacklist =
    lib.optionals (lib.versionOlder pkgs.cacert.version "3.131.1")
      [
        "emSign ECC Root CA - G3"
        "emSign ECC Root CA - C3"
        "emSign Root CA - C1"
      ];

  security.sudo.extraConfig = ''
    yusukemaruyama ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/darwin-rebuild
  '';

  fonts = {
    packages = with pkgs; [
      hackgen-nf-font
    ];
  };
}
