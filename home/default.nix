{ pkgs, config, lib, ... }:
{
  home.stateVersion = "25.11";

  home.packages = with pkgs; [
    # basics
    git gh jq ripgrep fd fzf bat eza htop btop wget tree tmux
    # Java / Spring
    jdk21 maven gradle
    # PostgreSQL client tools (the server runs in OrbStack/Docker)
    postgresql_17
    # neovim itself comes from programs.neovim below; its plugins need
    # ripgrep + fd (above), git and a C compiler (/usr/bin/cc from Xcode CLT)
    # Node (Pi coding agent needs >= 22.19); Pi itself is installed with npm, see below
    nodejs_24
    # passwords / GPG
    pass gnupg pinentry_mac
    # Linux VMs (vpnbox: torrent/agent VM behind AmneziaWG, see services/vpnbox)
    lima
    (writeShellScriptBin "vpn-shell" ''exec ${lima}/bin/limactl shell --workdir / vpnbox "$@"'')
    (writeShellScriptBin "vpnbox-load-config" ''exec /bin/bash ${config.home.homeDirectory}/.dotfiles/services/vpnbox/bin/vpnbox-load-config "$@"'')
    (writeShellScriptBin "vpnbox-maintenance" ''exec ${lima}/bin/limactl shell --workdir / vpnbox sudo /usr/local/sbin/vpnbox-maintenance "$@"'')
  ];

  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    # fzf-tab must be sourced after compinit (570) and before
    # zsh-autosuggestions (700) / zsh-syntax-highlighting (1200).
    # home-manager's programs.zsh.plugins sources plugins at order 900,
    # i.e. after autosuggestions, so source it explicitly here instead.
    initContent = lib.mkOrder 650 ''
      source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh

      # Let fzf-tab be the only completion menu.
      zstyle ':completion:*' menu no
      # Keep git's own ordering (recent branches first) for git checkout.
      zstyle ':completion:*:git-checkout:*' sort false
      # Preview directory contents when completing cd.
      zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always $realpath'
    '';
    shellAliases = {
      ll = "eza -la --git";
      rebuild = "sudo darwin-rebuild switch --flake ~/.dotfiles";
    };
  };

  programs.starship.enable = true;

  # ---- Neovim: lazy.nvim + oil + snacks (config lives in ~/.dotfiles/nvim) ----
  # The config dir is a symlink to the repo (not the read-only Nix store) so
  # lazy.nvim can write lazy-lock.json next to it and edits apply instantly.
  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    sideloadInitLua = true; # keep ~/.config/nvim a plain symlink to the repo
    withPython3 = false;
    withRuby = false;
  };
  xdg.configFile."nvim".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/nvim";

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.git = {
    enable = true;
    lfs.enable = true;
    settings = {
      user.name = "Hristo Trendafilov";
      # Default commit email (public / personal projects, incl. ~/mydev).
      user.email = "hristo@trendafilovi.eu";
      init.defaultBranch = "main";
      pull.rebase = true;
    };
    # Conditional includes; later matching includes win over earlier ones.
    includes = [
      # Work projects under ~/dev/ use the SoftwareOne address.
      {
        condition = "gitdir:~/dev/";
        contents.user.email = "hristo.trendafilov@softwareone.com";
      }
      # Exception: the dotfiles repo itself is public/personal.
      {
        condition = "gitdir:~/dev/dotfiles/";
        contents.user.email = "hristo@trendafilovi.eu";
      }
    ];
  };

  # ---- Pi coding agent (npm: @earendil-works/pi-coding-agent) ----
  # Global npm packages go to ~/.npm-global (the Nix store is read-only).
  # One-time install:  npm install -g --ignore-scripts @earendil-works/pi-coding-agent
  home.file.".npmrc".text = "prefix=${config.home.homeDirectory}/.npm-global\n";
  home.sessionPath = [
    "${config.home.homeDirectory}/.npm-global/bin"
    "${config.home.homeDirectory}/.orbstack/bin"
  ];

  # Pi -> local oMLX server (OpenAI-compatible, localhost only).
  home.file.".pi/agent/models.json".text = builtins.toJSON {
    "$schema" = "https://pi.dev/schemas/models.schema.json";
    providers.omlx = {
      baseUrl = "http://127.0.0.1:8000/v1";
      api = "openai-completions";
      apiKey = "omlx";
      models = [
        {
          id = "Qwen4-35B-A3B-oQ4e-mtp";
          name = "Qwen4 35B-A3B (local oMLX)";
          reasoning = true;
          input = [ "text" "image" ];
          contextWindow = 131072;
          maxTokens = 16384;
        }
      ];
    };
  };

  # ---- vpnbox VM autostart (Lima, see services/vpnbox/README.md) ----
  # User LaunchAgent: starts when hridi's session starts (keep auto-login on).
  # --foreground keeps the hostagent under launchd; restarts only if it crashes.
  launchd.agents.vpnbox = {
    enable = true;
    config = {
      # Guard: never let `limactl start` auto-create a default VM (which would
      # mount ~). Only start the instance created from services/vpnbox/vpnbox.yaml.
      ProgramArguments = [ "/bin/sh" "-c"
        "test -f $HOME/.lima/vpnbox/lima.yaml || exit 0; exec ${pkgs.lima}/bin/limactl start --foreground vpnbox" ];
      EnvironmentVariables = {
        HOME = config.home.homeDirectory;
        PATH = "${pkgs.lima}/bin:/usr/bin:/bin:/usr/sbin:/sbin";
      };
      RunAtLoad = true;
      KeepAlive = { SuccessfulExit = false; };
      ThrottleInterval = 60;
      StandardOutPath = "${config.home.homeDirectory}/vpnbox/launchd.log";
      StandardErrorPath = "${config.home.homeDirectory}/vpnbox/launchd.log";
    };
  };
}
