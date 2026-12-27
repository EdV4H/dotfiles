{ pkgs }:
{
  enable = true;
  # 本体は Homebrew の wezterm@nightly を使う。 nixpkgs 版は使っていないのに update のたびに
  # ビルドされ、 clang 23 で同梱の cairo が通らず update ごと失敗していた (2026-12-27)。
  # モジュールは package を null にできないので、 参照される wezterm.sh だけを持つ代わりを渡す。
  package = pkgs.writeTextDir "etc/profile.d/wezterm.sh" ''
    if [ -r /Applications/WezTerm.app/Contents/Resources/wezterm.sh ]; then
      . /Applications/WezTerm.app/Contents/Resources/wezterm.sh
    fi
  '';
  enableZshIntegration = true;
  extraConfig = builtins.readFile ./wezterm.lua;
}
