{
  description = "A very basic flake";

  inputs = {
    # 2026-06-12: Netskope SSL Bypass が入って cache hit 率が回復したので
    # nixos-unstable HEAD に戻す。 以前の問題 (asciidoc xmllint SIGKILL 等) は
    # local build 嵐が引き金だったので、 cache が引ける今は再発しないはず。
    # 過去の pin: github:nixos/nixpkgs/7e694d87970c8a280ac5420a5af2738a63ed2711
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # neovim-nightly-overlay: 一時的に無効化。 毎日 rev が更新されて nixpkgs を
    # 引っ張り直すたびに binary cache が間に合わず asciidoc などの local build が
    # 走り、 macOS sandbox の SIGKILL で詰まる。 通常の nixpkgs#neovim で間に合えば
    # こちらに戻すまでもないが、 nightly に戻すなら url を有効化して home-manager/default.nix
    # の overlay も復活させる。
    # neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    gws = {
      url = "github:googleworkspace/cli";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    gh-review-watcher = {
      url = "github:EdV4H/gh-review-watcher";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.8.0";
    port-patrol = {
      url = "github:EdV4H/port-patrol";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      nix-darwin,
      treefmt-nix,
      nixvim,
      gws,
      gh-review-watcher,
      port-patrol,
      nix-flatpak,
      ...
    }@inputs:
    let
      system = "aarch64-darwin";
      pkgs = import nixpkgs { inherit system; };

      # SteamOS 機。 機種でユーザー名や CPU が違うときはここを変える
      # (Steam Deck は deck / x86_64-linux)。
      steamos = {
        system = "x86_64-linux";
        username = "deck";
      };
      steamosPkgs = import nixpkgs { inherit (steamos) system; };
    in
    {
      apps.${system}.update = {
        type = "app";
        program = toString (
          pkgs.writeShellScript "update-script" ''
                        			set -e
                        			echo "Updating flake..."
                        			nix flake update
                        			echo "Updating home-manager..."
                        			nix run nixpkgs#home-manager -- switch --flake .#myHomeConfig
            				echo "Updating nix-darwin..."
                        			sudo /run/current-system/sw/bin/darwin-rebuild switch --flake .#ATR-LAP-OSX-YUSUKE-MARUYAMA
                        			echo "Update complete!"
                        		''
        );
      };

      # SteamOS 側の update。 flake.lock は更新せず、 commit 済みの版をそのまま適用する
      # (版を上げるのは Mac 側に寄せて、 2 台で flake.lock が食い違わないようにする)。
      apps.${steamos.system}.update = {
        type = "app";
        program = toString (
          steamosPkgs.writeShellScript "update-script" ''
            set -e
            echo "Updating home-manager..."
            ${
              home-manager.packages.${steamos.system}.home-manager
            }/bin/home-manager switch -b backup --flake .#steamos
            echo "Update complete!"
          ''
        );
      };

      homeConfigurations = {
        steamos = home-manager.lib.homeManagerConfiguration {
          pkgs = steamosPkgs;
          extraSpecialArgs = {
            inherit (steamos) username;
          };
          modules = [
            nix-flatpak.homeManagerModules.nix-flatpak
            ./nix/home-manager/steamos.nix
          ];
        };

        myHomeConfig = home-manager.lib.homeManagerConfiguration {
          pkgs = pkgs;
          extraSpecialArgs = {
            inherit inputs;
          };
          modules = [
            ./nix/home-manager/default.nix
          ];
        };
      };

      darwinConfigurations.ATR-LAP-OSX-YUSUKE-MARUYAMA = nix-darwin.lib.darwinSystem {
        system = system;
        modules = [ ./nix/nix-darwin/default.nix ];
      };

      formatter.${system} = treefmt-nix.lib.mkWrapper pkgs {
        projectRootFile = "flake.nix";
        programs = {
          nixfmt.enable = true;
        };
      };
    };
}
