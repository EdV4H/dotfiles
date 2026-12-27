{ pkgs, config, ... }:

{
  enable = true;
  dotDir = config.home.homeDirectory;

  # Enable useful features
  enableCompletion = true;
  autosuggestion.enable = true;
  syntaxHighlighting.enable = true;

  # History configuration
  history = {
    size = 100000;
    save = 100000;
    path = "${config.home.homeDirectory}/.zsh_history";
    ignoreDups = true;
    ignoreSpace = true;
    share = true;
  };

  # Shell aliases
  shellAliases = {
    # Navigation
    ".." = "cd ..";
    "..." = "cd ../..";
    "...." = "cd ../../..";

    # Git shortcuts
    g = "git";
    gs = "git status";
    gd = "git diff";
    gco = "git checkout";
    gcm = "git commit -m";
    gp = "git push";
    gl = "git pull";
    lg = "lazygit";

    # Directory listing
    ls = "ls --color=auto";
    la = "ls -la";
    ll = "ls -l";
    lt = "ls -lat";

    # Safety features
    rm = "rm -i";
    cp = "cp -i";
    mv = "mv -i";

    # Utilities
    cl = "clear";
    h = "history";
    hg = "history | grep";

    # Claude
    ccd = "command claude --dangerously-skip-permissions";
    cc = "command claude --remote-control";

    # Neovim
    v = "nvim";
    vi = "nvim";
    vim = "nvim";

    # Quick edits
    zshrc = "nvim ~/.zshrc";
    zshconf = "nvim ~/dotfiles/nix/home-manager/programs/zsh/default.nix";
    nixconf = "nvim ~/dotfiles/flake.nix";

    # System
    update = "cd ~/dotfiles && nix run .#update";
    rebuild = "cd ~/dotfiles && nix run .#update";

    # Package manager shortcuts (@antfu/ni, mise で管理)
    # ni - install
    # nr - run
    # nx - execute
    # nu - update
    # nun - uninstall
    # nci - clean install
    # na - agent alias
  };

  # Session variables
  sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    PAGER = "less";
    LESS = "-R";
    HAPPY_CLAUDE_PATH = "${config.home.homeDirectory}/.nix-profile/bin/claude";
  };

  # Init extra configuration
  initContent = ''
    # goenv (ensure Homebrew PATH is available before init)
    if [[ -x /opt/homebrew/bin/goenv ]]; then
      export PATH="/opt/homebrew/bin:$PATH"
      eval "$(/opt/homebrew/bin/goenv init -)"
    fi

    # Auto-start Zellij
    #
    # $ZELLIJ は zellij のペインの中でだけ立つのでネスト起動しない。 対話シェルに限るのは、
    # Claude Code (デスクトップアプリ含む) の Bash など非対話シェルで起動させないため。
    # Claude デスクトップアプリの Terminal パネルは対話シェルなのでこの条件をすり抜ける。
    # Claude がそこへコマンドを打ち込み出力を読むので、 マルチプレクサが挟まると壊れる。
    # パネルのシェルには TERM_PROGRAM=claude-desktop が立つので、 それで除外する。
    if [[ -z "$ZELLIJ" && -z "$VSCODE_INJECTION" && -o interactive \
          && "$TERM_PROGRAM" != claude-desktop ]]; then
      eval "$(zellij setup --generate-auto-start zsh)"
    fi

    # Enable vi mode
    bindkey -v
    export KEYTIMEOUT=1

    # Better vi mode indicators
    function zle-keymap-select {
      if [[ ''${KEYMAP} == vicmd ]] || [[ $1 = 'block' ]]; then
        echo -ne '\e[1 q'
      elif [[ ''${KEYMAP} == main ]] || [[ ''${KEYMAP} == viins ]] || [[ ''${KEYMAP} = "" ]] || [[ $1 = 'beam' ]]; then
        echo -ne '\e[5 q'
      fi
    }
    zle -N zle-keymap-select

    # Use beam cursor on startup
    echo -ne '\e[5 q'

    # Edit command line in vim
    autoload -z edit-command-line
    zle -N edit-command-line
    bindkey -M vicmd v edit-command-line

    # Better history search
    bindkey '^R' history-incremental-search-backward
    bindkey '^S' history-incremental-search-forward
    bindkey '^P' up-line-or-search
    bindkey '^N' down-line-or-search

    # Key bindings for autosuggestions
    bindkey '^ ' autosuggest-accept
    bindkey '^f' autosuggest-accept

    # FZF integration if available
    if command -v fzf &> /dev/null; then
      source ${pkgs.fzf}/share/fzf/key-bindings.zsh
      source ${pkgs.fzf}/share/fzf/completion.zsh
    fi

    # Directory shortcuts
    hash -d dotfiles="$HOME/dotfiles"
    hash -d nix="$HOME/dotfiles/nix"
    hash -d downloads="$HOME/Downloads"
    hash -d projects="$HOME/Projects"

    # Useful functions
    function mkcd() {
      mkdir -p "$1" && cd "$1"
    }

    function extract() {
      if [ -f "$1" ]; then
        case "$1" in
          *.tar.bz2) tar xjf "$1";;
          *.tar.gz) tar xzf "$1";;
          *.bz2) bunzip2 "$1";;
          *.gz) gunzip "$1";;
          *.tar) tar xf "$1";;
          *.tbz2) tar xjf "$1";;
          *.tgz) tar xzf "$1";;
          *.zip) unzip "$1";;
          *.Z) uncompress "$1";;
          *.7z) 7z x "$1";;
          *) echo "'$1' cannot be extracted via extract()";;
        esac
      else
        echo "'$1' is not a valid file"
      fi
    }

    # Quick backup function
    function backup() {
      cp "$1" "$1.bak"
    }

    # Claude wrapper function to disable --dangerously-skip-permissions
    function claude() {
      for arg in "$@"
      do
        if [[ "$arg" = "--dangerously-skip-permissions" ]]
        then
          echo "エラー: '--dangerously-skip-permissions' オプションは無効化されています。" >&2
          return 1
        fi
      done
      command claude "$@"
    }

    # Find and replace in current directory
    function find-replace() {
      if [ $# -ne 2 ]; then
        echo "Usage: find-replace <find-text> <replace-text>"
        return 1
      fi
      rg -l "$1" | xargs sed -i ${if pkgs.stdenv.hostPlatform.isDarwin then ''"" '' else ""}"s/$1/$2/g"
    }
  '';

  # Environment variables
  envExtra = ''
    # Set PATH
    export PATH="$HOME/.local/bin:$PATH"

    # Load Nix profile
    if [ -e ~/.nix-profile/etc/profile.d/nix.sh ]; then
      . ~/.nix-profile/etc/profile.d/hm-session-vars.sh
    fi

    # Set default language
    export LANG="en_US.UTF-8"
    export LC_ALL="en_US.UTF-8"

    # node / ni / ccusage は mise (programs.mise) がグローバル管理する。
  '';

  # Oh-my-zsh configuration
  oh-my-zsh = {
    enable = true;
    theme = "robbyrussell";
    plugins = [
      "git"
      "docker"
      "kubectl"
      "terraform"
      "aws"
      "npm"
      "node"
      "python"
      "golang"
      "rust"
      "tmux"
      "vi-mode"
      "history-substring-search"
      "colored-man-pages"
      "command-not-found"
      "extract"
      "z"
    ];
  };
}
